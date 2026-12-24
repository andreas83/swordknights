"""Who the two are and how they stand. Forward, left, up, in metres; degrees elsewhere."""
_U='macrodetails/universal-male-'
def _mix(old,muscle,race='caucasian'):
    y=1-old; m={}
    for age,a in (('young',y),('old',old)):
        m['macrodetails/%s-male-%s'%(race,age)]=a
        m[_U+age+'-averagemuscle-averageweight']=a*(1-muscle)
        m[_U+age+'-maxmuscle-averageweight']=a*muscle
    return m
MIX={'red':_mix(.25,.45),'blue':_mix(.35,.65)}
POSES={
 # cuts from above, off the back foot
 'red':dict(at=(.10,0,-.13),hips=(8,0,-20),chest=(24,-5,10),headr=(10,0,2),
   footL=(.52,.10,0,-4,0),footR=(-.52,-.12,.05,-38,38),kneeL=(1,.1,0),kneeR=(1,-.35,0),
   grips='RL',sword=dict(at=(.33,-.04,1.74),blade=(-.42,-.25,.87),edge=(1,0,.4),handR=(.62,.35,.62),handL=(.55,-.35,.70),gapR=0.,gapL=.11),
   elbowR=(.1,-1,-.35),elbowL=(.45,1,-.45),shrugR=(12,6),shrugL=(12,10)),
 # gives ground, blade across
 'blue':dict(at=(-.12,0,-.19),hips=(-2,3,-32),chest=(-3,4,-14),headr=(5,0,-2),
   footL=(.40,.12,0,2,0),footR=(-.42,-.16,0,-58,0),kneeL=(1,.15,0),kneeR=(.75,-.65,0),
   grips='RL',sword=dict(at=(.34,-.06,1.12),blade=(.50,.30,.81),edge=(1,0,-.4),handR=(.86,.28,.10),handL=(.80,-.45,.20),gapR=0.,gapL=.11),
   elbowR=(-.2,-.8,-.7),elbowL=(.1,.7,-.8),shrugR=(4,8),shrugL=(2,8)),
}
import copy
BEFORE={}
b=copy.deepcopy(POSES['red']); b.update(at=(-.12,0,-.06),hips=(2,0,-35),chest=(4,-2,-14),footL=(.22,.12,.06,-4,12)); b['sword'].update(at=(.06,-.10,1.66),blade=(-.75,-.35,.45)); BEFORE['red']=b
b=copy.deepcopy(POSES['blue']); b.update(at=(.06,0,-.10),hips=(4,2,-26)); b['sword'].update(at=(.50,-.05,1.02)); BEFORE['blue']=b
WIND={'red':(260,(-.9,-.5,.05)),'blue':(260,(.9,.5,.05))}
SOFT=dict(selfc=False,quality=6,mass=.45,bend=.35,tension=14)
WEAR={
 'red':dict(ready=[('pants01','toigo_wool_pants','Pants'),('shoes01','culturalibre_male_boots','Boots'),('gloves01','toigo_gloves_medium','Gloves')],
    tunic=dict(hem=.52,ease=.030,flare=.30),cloth=SOFT,hood=dict(cape=.055,wide=.185,deep=.150),hoodcloth=dict(bend=4.,tension=30,mass=.3,selfc=False,quality=6)),
 'blue':dict(ready=[('pants01','toigo_wool_pants','Pants'),('shoes01','culturalibre_male_boots','Boots'),('gloves01','toigo_gloves_medium','Gloves')],
    tunic=dict(hem=.54,ease=.028,flare=.22,nobody_behind=True),cloth=SOFT,cloakcloth=dict(selfc=False,quality=7,mass=.6,bend=1.5),cloak=dict(hem=.30),mail=True),
}
