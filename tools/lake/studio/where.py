"""Where the studio finds what it is built from, and puts what it makes.

LAKE_WORK is a directory outside the repository, because what lies in it runs to gigabytes:

    dl/ph/<asset>/            Poly Haven models, textures and the sky, as downloaded
    dl/mh/<pack>/             MakeHuman asset packs
    dl/mpfb/repo/             the MPFB repository, for its data directory; none of its code is run
    src/                      figures as .blend files, poses.json from tools/lake/pose_dump.gd
    renders/                  pictures

docs/world-lake.md lists every asset with its source and licence.
"""
import os

WORK = os.path.join(os.path.abspath(os.environ['LAKE_WORK']), '')
DL, SRC, OUT = WORK + 'dl/', WORK + 'src/', WORK + 'renders/'
PH, MH = DL + 'ph/', DL + 'mh/'
LEVEL = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../../levels/world_lake.txt')
