import unittest

from jenkins.render_morning_report import build_report, grade


class MorningReportTests(unittest.TestCase):
    def test_disk_grade_boundaries(self):
        self.assertEqual(grade(59, [(60, "A"), (75, "B"), (85, "C")]), "A")
        self.assertEqual(grade(60, [(60, "A"), (75, "B"), (85, "C")]), "B")
        self.assertEqual(grade(85, [(60, "A"), (75, "B"), (85, "C")]), "F")

    def test_missing_metric_marks_report_unstable(self):
        report, failed = build_report({
            "hostname": "shop",
            "uptime_seconds": 90000,
            "uptime_human": "1 days",
            "cpu": {"load_1m": 0.1, "cpu_count": 4},
            "memory": {"total_mb": 1000, "used_mb": 100, "available_mb": 900},
            "disk": {"used_percent": None, "command": ""},
            "top_processes": ["PID COMMAND %CPU %MEM", "1 init 0.0 0.1"],
            "docker_ps": "CONTAINER ID\\n",
            "open_ports": "Netid State\\n",
            "errors": [],
        })
        self.assertTrue(failed)
        self.assertIn("Root disk", report)
        self.assertIn(">F</td>", report)


if __name__ == "__main__":
    unittest.main()
