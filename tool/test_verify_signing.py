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

if __name__ == "__main__":
    unittest.main()
