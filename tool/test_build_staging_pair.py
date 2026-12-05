import copy
import unittest

from build_staging_pair import PACKAGES, staging_inputs


class StagingInputsTest(unittest.TestCase):
    def setUp(self):
        self.config = {
            "project_info": {"project_id": "aihc-isolated-stage", "project_number": "1234"},
            "client": [{
                "client_info": {"android_client_info": {"package_name": package},
                                "mobilesdk_app_id": f"1:1234:android:{i}"},
                "api_key": [{"current_key": "sample-only"}],
            } for i, package in enumerate(PACKAGES, 1)],
        }

    def test_uses_one_project_and_distinct_apps(self):
        patient, staff = staging_inputs(self.config, "aihc-isolated-stage")
        self.assertEqual(patient["AIHC_STAGING_PROJECT_ID"], staff["AIHC_STAGING_PROJECT_ID"])
        self.assertNotEqual(patient["AIHC_STAGING_APP_ID"], staff["AIHC_STAGING_APP_ID"])

    def test_rejects_production_demo_or_unexpected_project(self):
        for project in ("aihc-81ac1", "demo-aihealthcare", "other-stage"):
            cfg = copy.deepcopy(self.config)
            cfg["project_info"]["project_id"] = project
            expected = project if project != "other-stage" else "aihc-isolated-stage"
            with self.subTest(project=project), self.assertRaises(ValueError):
                staging_inputs(cfg, expected)

    def test_requires_two_staging_registrations(self):
        for replacement in ("com.diems.aihplus", PACKAGES[0]):
            cfg = copy.deepcopy(self.config)
            cfg["client"][1]["client_info"]["android_client_info"]["package_name"] = replacement
            with self.subTest(replacement=replacement), self.assertRaises(ValueError):
                staging_inputs(cfg, "aihc-isolated-stage")

    def test_rejects_incorrect_sender_and_duplicate_app_id(self):
        for app_id in ("1:5678:android:2", "1:1234:android:1"):
            cfg = copy.deepcopy(self.config)
            cfg["client"][1]["client_info"]["mobilesdk_app_id"] = app_id
            with self.subTest(app_id=app_id), self.assertRaises(ValueError):
                staging_inputs(cfg, "aihc-isolated-stage")


if __name__ == "__main__":
    unittest.main()
