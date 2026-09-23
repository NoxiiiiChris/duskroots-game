"""Isolated regression fixtures; synthetic geometry is not human art acceptance."""
import json
from pathlib import Path
import tempfile
import unittest
from PIL import Image, ImageDraw
import qa


class CandidateQA(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.base = Path(self.tmp.name).resolve()
        self.root = self.base / 'candidate'; self.root.mkdir()
        self.im = Image.new('RGBA', (32,32))
        ImageDraw.Draw(self.im).rectangle((10,5,17,26), fill=(60,80,100,255))
        ImageDraw.Draw(self.im).rectangle((10,23,23,26), fill=(20,30,40,255))
        self.frames = []
        sheet = Image.new('RGBA', (256,32))
        for i in range(8):
            name = f'east/frames/frame_{i:02d}.png'
            path = self.root/name; path.parent.mkdir(parents=True,exist_ok=True)
            self.im.save(path); self.frames.append(name); sheet.paste(self.im,(32*i,0))
        sheet.save(self.root/'sheet.png')
        self.manifest = dict(schema_version=1, character='fixture', animation='walk', expected_directions=['east'],
                             frame_size=[32,32],frame_count=8,durations_ms=[100]*8,loop=True,pivot=[16,27],
                             directions={'east':{'frames':self.frames,'sheet':'sheet.png'}})
        self.save()

    def tearDown(self): self.tmp.cleanup()
    def save(self): qa.write_json(self.root/'manifest.json', self.manifest)
    def report(self): return qa.check(self.root)

    def test_positive_and_review_boundaries(self):
        report = self.report()
        self.assertEqual(report['technical_status'],'PASS')
        self.assertEqual(report['visual_status'],'REVIEW')
        self.assertTrue(any(r['method']=='loop_seam' for r in report['checks']))
        self.assertEqual(len(report['hashes']),10)

    def test_corrupted_sheet_and_alpha(self):
        image = self.im.copy(); image.putpixel((12,12),(60,80,100,127)); image.save(self.root/self.frames[0])
        report = self.report()
        failed = {r['method'] for r in report['checks'] if r['status']=='FAIL'}
        self.assertTrue({'alpha_values','sheet_assembly'} <= failed)

    def test_corrupted_foot_and_limb(self):
        self.im.save(self.root/'reference.png')
        damaged = self.im.copy(); ImageDraw.Draw(damaged).rectangle((14,5,23,26), fill=(0,0,0,0))
        damaged.save(self.root/'damaged.png')
        self.manifest['local_parts'] = [dict(name='far_leg_and_foot',direction='east',frame=0,path='damaged.png',reference='reference.png',axis=[[13,5],[13,22]],reference_axis=[[13,5],[13,22]],tolerances={
            'median_perpendicular_width':{'range':[8,8],'reason':'synthetic complete leg has eight pixels across its vertical axis'},
            'opaque_area':{'range':[200,200],'reason':'synthetic fixture original full leg and boot area is 200 pixels'}})]
        self.save(); report = self.report()
        self.assertTrue(any(r['method']=='local_median_perpendicular_width' and r['status']=='FAIL' for r in report['checks']))
        self.assertTrue(any(r['method']=='local_opaque_area' and r['status']=='FAIL' for r in report['checks']))

    def test_local_reference_passes(self):
        self.im.save(self.root/'reference.png')
        self.manifest['local_parts'] = [dict(name='leg',direction='east',path='reference.png',reference='reference.png',axis=[[13,5],[13,22]],reference_axis=[[13,5],[13,22]],tolerances={'median_perpendicular_width':{'range':[8,8],'reason':'exact synthetic reference'}})]
        self.save(); self.assertEqual(self.report()['technical_status'],'PASS')

    def test_stale_approval(self):
        report = self.report()
        approval = {'hashes':report['hashes'],'directions':{'east':{'status':'approved','reviewer':'fixture human','evidence':'fixture playback note','reference':'fixture reference'}}}
        self.assertTrue(qa.validate_approvals(report,approval))
        self.manifest['durations_ms'] = [99]*8; self.save()
        with self.assertRaisesRegex(ValueError,'stale'): qa.validate_approvals(self.report(),approval)
        with self.assertRaises(ValueError): qa.validate_approvals(report, {'hashes':report['hashes']})

    def test_unsafe_paths(self):
        for name in ('../outside','/tmp/outside','east/../outside','./manifest.json','a\\b','east//x'):
            with self.assertRaises(ValueError): qa.safe_path(self.root,name)
        (self.root/'link').symlink_to(self.base, target_is_directory=True)
        with self.assertRaises(ValueError): qa.safe_path(self.root,'link/a')
        with self.assertRaises(ValueError): qa.transfer(self.root,['manifest.json'],self.root,'backup')

    def test_backup_restore_hashes(self):
        backup = qa.transfer(self.root,['manifest.json',self.frames[0]],self.base/'backup','backup')
        restored = qa.restore(backup,self.base/'restored')
        for name in ('manifest.json',self.frames[0]): self.assertEqual(qa.digest(self.root/name),qa.digest(restored/name))
        (backup/self.frames[0]).write_bytes(b'damaged')
        with self.assertRaisesRegex(ValueError,'hash mismatch'): qa.restore(backup,self.base/'bad-restore')
        self.assertFalse((self.base/'bad-restore').exists())

    def test_no_godot_target(self):
        game = self.base/'game'; game.mkdir(); (game/'project.godot').write_text('')
        with self.assertRaises(ValueError): qa.new_target(game/'backup')

    def test_malformed_inputs(self):
        original = json.loads(json.dumps(self.manifest))
        for key, value in [('schema_version', True), ('directions', {'east':None}), ('directions', {'east':{'frames':None}}), ('allowed_alpha', 255), ('palette', ['bad']), ('local_parts', [None]), ('extra_files', [False])]:
            self.manifest = json.loads(json.dumps(original)); self.manifest[key] = value; self.save()
            self.assertEqual(self.report()['technical_status'], 'FAIL', key)
        qa.write_json(self.root/'manifest.json',None)
        with self.assertRaisesRegex(ValueError, 'JSON object'): self.report()
        self.manifest = original; self.save(); report = self.report()
        with self.assertRaises(ValueError):
            qa.validate_approvals(report, {'hashes':report['hashes'],'directions':{'east':{'status':'approved','reviewer':True,'evidence':True,'reference':True}}})

    def test_bad_metadata(self):
        self.manifest['loop']='yes'; self.save()
        self.assertEqual(self.report()['technical_status'],'FAIL')


if __name__ == '__main__': unittest.main()
