import os
import tempfile
import unittest

import helpers  # noqa: F401
import vda_model


class VdaFilesTest(unittest.TestCase):
    def test_verify(self):
        with tempfile.TemporaryDirectory() as t:
            bad = vda_model.verify_vda(t)
            self.assertEqual(len(bad), len(vda_model.VDA_FILES))
            self.assertTrue(all(b.endswith('missing') for b in bad))
            p = os.path.join(t, 'video_depth_anything', 'video_depth.py')
            os.makedirs(os.path.dirname(p))
            with open(p, 'w') as f:
                f.write('tampered')
            bad = vda_model.verify_vda(t)
            self.assertIn('video_depth_anything/video_depth.py: differs from commit 4f5ae23', bad)
            with open(os.path.join(t, 'video_depth_anything', '__init__.py'), 'w') as f:
                f.write('print(1)')                      # would run on import: refused
            self.assertIn('video_depth_anything/__init__.py: not in commit 4f5ae23', vda_model.verify_vda(t))

    def test_known_files_are_the_commit_tree(self):
        """The hashed and the tolerated files together are exactly `git ls-tree -r 4f5ae23 -- video_depth_anything utils`
        (recorded in vda_model.VDA_TREE_AT_COMMIT), so a genuine download never fails the unknown-file check."""
        known = (set(vda_model.VDA_FILES) - {'LICENSE'}) | vda_model.VDA_OTHER_PY
        self.assertEqual(sorted(known), sorted(vda_model.VDA_TREE_AT_COMMIT))

    @unittest.skipUnless(os.environ.get('FFXVR_VDA_REF'), 'set FFXVR_VDA_REF to a clone of Video-Depth-Anything at 4f5ae23')
    def test_reference_checkout(self):
        self.assertEqual(vda_model.verify_vda(os.environ['FFXVR_VDA_REF']), [])

    def test_pins(self):
        self.assertEqual(len(vda_model.VDA_COMMIT), 40)
        self.assertIn('Video-Depth-Anything-Small', vda_model.WEIGHTS_URL)    # never Base / Large (CC-BY-NC)
        self.assertTrue(vda_model.WEIGHTS_URL.endswith('video_depth_anything_vits.pth'))
        self.assertEqual(vda_model.VITS_CONFIG['encoder'], 'vits')

    def test_weights_pinned(self):
        # the weights at a fixed Hugging Face revision (never 'main') with their SHA-256, the same in the launcher script
        import re
        self.assertRegex(vda_model.WEIGHTS_REV, r'^[0-9a-f]{40}$')
        self.assertIn('/resolve/' + vda_model.WEIGHTS_REV + '/', vda_model.WEIGHTS_URL)
        self.assertRegex(vda_model.WEIGHTS_SHA256, r'^[0-9a-f]{64}$')
        ps1 = os.path.join(os.path.dirname(os.path.abspath(vda_model.__file__)), '..', 'convert-fmv-depth.ps1')
        with open(ps1, encoding='utf-8') as f:
            src = f.read()
        self.assertEqual(re.findall(r"^\$WeightsRev\s*=\s*'([0-9a-f]*)'", src, re.M), [vda_model.WEIGHTS_REV])
        self.assertEqual(re.findall(r"^\$WeightsSha256\s*=\s*'([0-9a-f]*)'", src, re.M), [vda_model.WEIGHTS_SHA256])
        self.assertIn('/resolve/$WeightsRev/$WeightsName', src)
        self.assertNotIn('resolve/main', src)


if __name__ == '__main__':
    unittest.main()
