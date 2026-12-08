"""Redraw the Quran cards' strips in the Mushaf font and sign them again.

The eleven Quran passes carry their ayat as a picture (strip@2x/@3x.png), so the
font can only change by redrawing that picture and signing the pass afresh. The
adhkar passes are not touched. Private keys never enter the repository.

Usage:
  python3 store/wallet/resign-quran.py --key pass.key --certificate pass.pem --chain wwdr.pem

Needs Pillow (palette PNGs keep the passes small) and the Pass Type ID
certificate for pass.com.ibrahim.athar. A new serial tag makes the redrawn card
a new pass: a card already in someone's Wallet keeps its old picture, and the
app offers the new one instead of calling the old one "added".
"""
import argparse, hashlib, io, json, pathlib, shutil, subprocess, tempfile, zipfile
from PIL import Image

parser = argparse.ArgumentParser()
for flag in ('key', 'certificate', 'chain'):
    parser.add_argument('--' + flag, required=True, type=pathlib.Path)
parser.add_argument('--serial-tag', default='paper-17')
args = parser.parse_args()

root = pathlib.Path(__file__).resolve().parents[2]
folder = root / 'Athar/Resources/WalletPasses'
catalogue = json.loads((folder / 'passes.json').read_text())
quran = [card for card in catalogue if card['kind'] == 'quran']


def palette_png(path):
    """The strip is two flat colours and their blends: 64 shades are lossless to the eye."""
    image = Image.open(path).convert('RGB')
    out = io.BytesIO()
    image.quantize(colors=64, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE) \
         .save(out, 'PNG', optimize=True)
    return out.getvalue()


with tempfile.TemporaryDirectory(prefix='athar-wallet-') as temp:
    tmp = pathlib.Path(temp)
    subprocess.run(['swiftc', '-O', '-module-cache-path', str(tmp / 'module-cache'),
                    str(root / 'store/wallet/quran-strips/main.swift'),
                    str(root / 'Athar/Models/MadinahLayout.swift'),
                    '-o', str(tmp / 'strips')], check=True)
    subprocess.run([str(tmp / 'strips'), str(root), str(tmp / 'art')], check=True)

    serials = {}
    for card in quran:
        work = tmp / 'pass' / card['id']
        work.mkdir(parents=True)
        with zipfile.ZipFile(folder / (card['id'] + '.pkpass')) as archive:
            # Only the pass assets, never arbitrary archive paths.
            for name in archive.namelist():
                if '/' not in name and name not in ('manifest.json', 'signature'):
                    (work / name).write_bytes(archive.read(name))
        for scale in ('2x', '3x'):
            (work / f'strip@{scale}.png').write_bytes(palette_png(tmp / 'art' / card['id'] / f'strip@{scale}.png'))
        metadata = json.loads((work / 'pass.json').read_text())
        assert metadata['serialNumber'] == card['serial'], card['id']
        serials[card['id']] = f"athar-{card['id']}-{args.serial_tag}"
        metadata['serialNumber'] = serials[card['id']]
        (work / 'pass.json').write_text(json.dumps(metadata, ensure_ascii=False, indent=1))

        manifest = {p.name: hashlib.sha1(p.read_bytes()).hexdigest() for p in work.iterdir() if p.is_file()}
        (work / 'manifest.json').write_text(json.dumps(manifest, sort_keys=True))
        subprocess.run(['openssl', 'smime', '-binary', '-sign', '-certfile', str(args.chain),
                        '-signer', str(args.certificate), '-inkey', str(args.key),
                        '-in', str(work / 'manifest.json'), '-out', str(work / 'signature'),
                        '-outform', 'DER'], check=True)
        subprocess.run(['openssl', 'smime', '-verify', '-binary', '-inform', 'DER',
                        '-in', str(work / 'signature'), '-content', str(work / 'manifest.json'),
                        '-noverify', '-out', str(tmp / 'verified')], check=True, stderr=subprocess.DEVNULL)
        with zipfile.ZipFile(tmp / (card['id'] + '.pkpass'), 'w', zipfile.ZIP_DEFLATED) as archive:
            for asset in sorted(work.iterdir()):
                archive.write(asset, asset.name)

    # Only replace shipped files after every signature has been verified.
    for card in quran:
        shutil.copyfile(tmp / (card['id'] + '.pkpass'), folder / (card['id'] + '.pkpass'))
        shutil.copyfile(tmp / 'pass' / card['id'] / 'strip@3x.png', folder / (card['id'] + '-preview.png'))
        card['serial'] = serials[card['id']]

text = (folder / 'passes.json').read_text()
indent = 2 if text.startswith('[\n  ') else 1 if text.startswith('[\n ') else None
(folder / 'passes.json').write_text(json.dumps(catalogue, ensure_ascii=False, indent=indent)
                                    + ('\n' if text.endswith('\n') else ''))
print(f'Redrew and signed {len(quran)} Quran passes ({args.serial_tag}).')
