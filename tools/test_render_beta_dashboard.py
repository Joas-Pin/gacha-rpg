import unittest
from render_beta_dashboard import render
class DashboardTest(unittest.TestCase):
    def test_escaping_and_no_external_resources(self):
        result=render({"policy":[1,40,1,1,1,1],"members":{"active":1},"invites_available":2,"feedback":[["<script>alert(1)</script>",3,1]],"privacy":[],"commands":{}})
        self.assertIn("&lt;script&gt;",result)
        self.assertNotIn("<script>",result)
        self.assertNotIn("https://",result)
        self.assertIn("default-src 'none'",result)
if __name__=="__main__":unittest.main()
