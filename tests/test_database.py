import json, unittest
from pathlib import Path
class DatabaseTest(unittest.TestCase):
    def test_records(self):
        root=json.loads((Path(__file__).resolve().parents[1]/'data/players.json').read_text())
        p=root['players']
        self.assertEqual(root['schema_version'],1)
        self.assertEqual(len(p),40)
        self.assertEqual(len({x['id'] for x in p}),40)
        self.assertEqual({x['ovr'] for x in p},set(range(120,131)))
        self.assertEqual({x['category'] for x in p},{'Legendary','Icon','Hero','Modern'})
        for x in p:
            self.assertIn(x['position'], 'GK CB LB RB LWB RWB CDM CM CAM LM RM LW RW ST'.split())
            self.assertEqual(set(x['attributes']),set('pace shooting passing dribbling defending physical goalkeeping'.split()))
            self.assertTrue(all(type(v)==int and 0<=v<=150 for v in x['attributes'].values()))
            self.assertTrue(all(x[k] for k in ['name','nation','club','league']))
if __name__=='__main__': unittest.main()
