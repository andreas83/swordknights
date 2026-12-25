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
# stands and looks out over the water, the sword let down: how the opening finds him
def _low(at,arm,blade):
    q=sum(x*y for x,y in zip(arm,blade)); h=[x-y*q for x,y in zip(arm,blade)]; n=sum(x*x for x in h)**.5
    return dict(at=at,blade=blade,handR=tuple(x/n*.835+y*.55 for x,y in zip(h,blade)))
POSES['red_wait']=dict(at=(0,0,-.012),hips=(1,0,-6),chest=(1,0,-4),headr=(-3,0,6),
   footL=(.03,.115,0,14,0),footR=(-.05,-.125,0,-16,0),kneeL=(1,.25,0),kneeR=(1,-.25,0),
   grips='R',sword=_low((.10,-.37,.86),(.12,-.16,-.98),(.50,-.34,-.80)),
   handL=((.06,.30,.80),(.12,.10,-.98),(-.1,.6,-.2)),curlL=(28,34,20),thumbL=(-12,14,14),
   elbowR=(-.6,-.5,-.6),elbowL=(-.6,.5,-.6))
# waits for somebody to come to him: feet apart, and the point of the sword let down before him
POSES['blue_wait']=dict(at=(0,0,-.03),hips=(1,0,4),chest=(2,0,8),headr=(3,0,-6),
   footL=(.10,.17,0,12,0),footR=(-.10,-.17,0,-20,0),kneeL=(1,.3,0),kneeR=(1,-.3,0),
   grips='R',sword=_low((.20,-.30,.92),(.30,-.20,-.93),(.62,-.10,-.78)),
   handL=((.05,.33,.82),(.12,.14,-.97),(-.1,.6,-.2)),curlL=(40,50,30),thumbL=(-12,14,14),
   elbowR=(-.6,-.6,-.5),elbowL=(-.6,.6,-.5))
import copy
BEFORE={}
b=copy.deepcopy(POSES['red']); b.update(at=(-.12,0,-.06),hips=(2,0,-35),chest=(4,-2,-14),footL=(.22,.12,.06,-4,12)); b['sword'].update(at=(.06,-.10,1.66),blade=(-.75,-.35,.45)); BEFORE['red']=b
b=copy.deepcopy(POSES['blue']); b.update(at=(.06,0,-.10),hips=(4,2,-26)); b['sword'].update(at=(.50,-.05,1.02)); BEFORE['blue']=b
WIND={'red':(260,(-.9,-.5,.05)),'blue':(260,(.9,.5,.05))}
SOFT=dict(selfc=False,quality=6,mass=.45,bend=.35,tension=14)
WEAR={
 'red':dict(ready=[('pants01','toigo_wool_pants','Pants'),('shoes01','culturalibre_male_boots','Boots'),('gloves01','toigo_gloves_medium','Gloves')],
    tunic=dict(hem=.235,ease=.040,flare=.26,bell=.075),cloth=SOFT,rope=True,hood=dict(cape=.120,wide=.250,deep=.190,peak=.030),hoodcloth=dict(bend=4.,tension=30,mass=.3,selfc=False,quality=6)),
 'blue':dict(ready=[('pants01','toigo_wool_pants','Pants'),('shoes01','culturalibre_male_boots','Boots'),('gloves01','toigo_gloves_medium','Gloves')],
    tunic=dict(hem=.54,ease=.028,flare=.22,nobody_behind=True),cloth=SOFT,cloakcloth=dict(selfc=False,quality=7,mass=.6,bend=1.5),cloak=dict(hem=.30),mail=True),
}
