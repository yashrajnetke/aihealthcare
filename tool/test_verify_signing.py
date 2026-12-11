import unittest
from verify_signing import verify, EXPECTED

class SigningPolicyTest(unittest.TestCase):
    def test_registered_certificate(self):
        verify(f"V2 Signer: certificate SHA-1 digest: {EXPECTED['1']}\n"
               f"V2 Signer: certificate SHA-256 digest: {EXPECTED['256']}\n")

    def test_missing_wrong_or_extra_certificate(self):
        for text in ["", "V2 Signer: certificate SHA-1 digest: 1234",
                     f"Signer #1 certificate SHA-1 digest: {EXPECTED['1']}\n"
                     f"Signer #1 certificate SHA-256 digest: {EXPECTED['256']}\n"
                     "Signer #2 certificate SHA-1 digest: 1234"]:
            with self.assertRaises(ValueError):
                verify(text)

    def test_single_numbered_signer_and_colon_separated_digest(self):
        digest = ':'.join(EXPECTED['256'][i:i+2] for i in range(0, 64, 2))
        verify(f"Number of signers: 1\n"
               f"Signer #1 certificate SHA-1 digest: {EXPECTED['1']}\n"
               f"Signer #1 certificate SHA-256 digest: {digest.upper()}\n")

    def test_rejects_split_duplicate_and_malformed_signer_evidence(self):
        one = f"Signer #1 certificate SHA-1 digest: {EXPECTED['1']}\n"
        two = f"Signer #1 certificate SHA-256 digest: {EXPECTED['256']}\n"
        for text in [one + two.replace('#1', '#2'), one + two + one,
                     one + two + "Signer #2 certificate SHA-1 digest: invalid\n",
                     one + two + "Signer #2 certificate SHA-256 digest: \n",
                     "Number of signers: 2\n" + one + two,
                     "Number of signers: invalid\n" + one + two,
                     one + two.replace(EXPECTED['256'], ':' + EXPECTED['256'])]:
            with self.subTest(text=text), self.assertRaises(ValueError):
                verify(text)

if __name__ == "__main__":
    unittest.main()
