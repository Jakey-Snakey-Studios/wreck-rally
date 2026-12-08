# The second wave of Scrap Dome cars, built on the newer base-fleet bodies.
# name, base, kind, wing, price, spd, acc, grip, hp, col, stripe, size(2-4), special[mech,name,desc,cd,col,label], blurb, extra
NEW = [
 ('Pipsqueak','dz_lasley','hatch',0,1500,340,345,8.6,70,'#2f7ff0','#ffffff',2,['blink','Hop It','Hops 18 metres ahead, wrecking anything in between.',8,'#6ab4ff','Hop'],'Small enough to park in a shopping cart.',{}),
 ('Hatchet','dz_ace','hatch',0,3000,360,320,8.2,110,'#1fae5b',0,3,['hornet','Pocket Rockets','Six straight rockets in a wide fan.',9,'#7dff3a','Rockets'],'A school-run hatchback with a hidden mean streak.',{}),
 ('Landlord','dz_negotiator','sedan',0,5500,370,280,7.2,210,'#6b4a2e',0,3,['sticky','Eviction Notice','Sticks a bomb on the car ahead. You have ten seconds to leave.',10,'#ffd23f','Evict'],'Raises the rent every lap.',{}),
 ('Carpool','dz_urban10','hatch',0,6000,370,290,7.4,190,'#b8bec6',0,3,['cluster','Juice Box Barrage','Lobs a cooler that bursts into six bomblets.',11,'#ff9a3a','Juice'],'Seven seats, seven opinions, one driver.',{}),
 ('Goat','dz_eugene','van',0,8000,375,290,7.6,220,'#9aa06a',0,3,['ram','Headbutt','Four seconds of armour and boost. Rams hit three times harder.',12,'#e0d080','Butt'],'Climbs anything. Eats anything.',{}),
 ('Nomad','dz_traveller','van',0,10000,380,285,7.1,250,'#e8dcc0','#e3261b',4,['trash','Yard Sale','Dumps five boxes of junk behind you. They explode.',11,'#e0a050','Yard Sale'],'Lives in the arena now. Has a little stove.',{'xt':'rack'}),
 ('Mullet','dz_doutrive','pickup',0,11000,400,320,7.5,230,'#7a1424','#ffd23f',3,['buck','Party in the Back','A rear blast that throws anything behind you.',8,'#ff5ad0','Party'],'Business in the front. Party in the back.',{'bed':1}),
 ('Boulder','dz_bokaroo','van',0,13000,390,300,7.8,260,'#d98a2b',0,4,['shock','Rockslide','Slams the ground. Everything close gets thrown.',10,'#c89a5a','Slide'],'Goes anywhere, slowly. Then through it.',{}),
 ('Neon','dz_tozzo','sedan',1,15000,430,370,8.3,140,'#ffe600','#16181b',3,['fireworks','Light Show','Eight homing fireworks in every colour.',12,'#ff5ad0','Lights'],'More underglow than engine.',{}),
 ('Popup','dz_lolita','coupe',0,16000,430,380,8.8,120,'#e3261b',0,2,['oil','Peekaboo','Dumps a wide oil slick. Anyone behind you spins out.',9,'#ffb020','Slick'],'Blinks its headlights at you. Then wrecks you.',{}),
 ('Boss','dz_trinity','sedan',0,18000,425,340,7.9,200,'#141418',0,3,['honk','Hostile Takeover','A sonic blast that blows cars out of your way.',9,'#c9a44a','Takeover'],'Never drives. Always arrives.',{}),
 ('Zipper','dz_roadster','coupe',0,21000,445,400,9.0,125,'#ff7a1a','#16181b',2,['tesla','Zap Strap','Lightning that jumps between up to four cars.',10,'#8ad0ff','Zap'],'Top down, foot down.',{}),
 ('Wedge','dz_libeccio','coupe',0,22000,445,380,8.5,150,'#c8102e',0,3,['rail','Doorstop','One huge bolt through every car in a line.',10,'#9fe8ff','Rail'],'Shaped like the thing you hold a door open with.',{}),
 ('Stallion','dz_palomino','muscle',0,24000,450,370,7.9,190,'#1e4fa0','#ffffff',3,['burner','Stampede','A monster boost that leaves a river of fire.',11,'#ff8a2a','Stampede'],'Big V8, no brakes worth mentioning.',{}),
 ('Pest Control','dz_exterminator','coupe',1,28000,455,380,8.2,180,'#2b2b2b',0,3,['venom','Bug Spray','Three toxic globs that leave burning green pools.',10,'#7dff3a','Spray'],'Your car has bugs. It is here to help.',{}),
 ('Jukebox','dz_duntov','coupe',1,32000,455,360,8.4,175,'#5ec9c0','#ffffff',3,['freeze','Cool Cat','Sprays a freezing cone. Frozen cars crawl and slide.',10,'#9fe8ff','Freeze'],'Plays the oldies. Loudly.',{}),
 ('Rooster','dz_gallo','coupe',1,35000,470,410,8.9,170,'#f4f4f4','#e3261b',3,['hellmouth','Wake-Up Call','Three seconds of roaring flamethrower.',11,'#ff6a1a','Flames'],'Twin turbos. Crows at sunrise.',{}),
 ('Juggernaut','dz_rancher','pickup',0,45000,430,330,7.6,300,'#b3120a',0,4,['shock','Monster Stomp','Bounces on the big tires and slams down. Everything close gets thrown.',10,'#ffb020','Stomp'],'Lifted, loud and a little too tall.',{'bed':1}),
 ('Deadlift','dz_flatbed','pickup',0,48000,420,320,7.2,380,'#2f5aa8',0,4,['crate','Drop Shipment','Fires a steel crate that flattens whatever it hits.',9,'#e0a050','Drop'],'Hauls steel. Now it throws it.',{'bed':1}),
 ('Wrecker','dz_towtruck','pickup',0,55000,425,325,7.3,400,'#ffb020','#16181b',4,['tow','Repo Man','Harpoons the car ahead and yanks it into your bumper.',9,'#e8eef4','Repo'],'Your car is being repossessed. Right now.',{}),
 ('Scalpel','dz_nfr','super',0,65000,500,440,9.3,180,'#ffd23f','#16181b',2,['orbital','Precision Strike','Marks a target. A beam from space lands a second later.',13,'#2fd0ff','Strike'],'Light, precise and cuts clean through traffic.',{}),
 ('Guillotine','dz_apx','super',0,80000,515,445,9.2,190,'#e8e8e8','#e3261b',2,['spin','Chop Shop','Spins on the spot with blades out. Shreds anything close.',9,'#f2f2f2','Chop'],'A seventies wedge with an edge.',{}),
 ('Stopwatch','dz_maureen','super',0,140000,575,480,10.0,200,'#16181b',0,2,['artillery','Pit Stop','Four mortar shells on whoever you are locked onto.',12,'#ffd23f','Shells'],'Built for twenty-four hours. Needs about twenty-four seconds.',{}),
 ('Vault','dz_md84','armored',0,200000,500,400,8.4,480,'#56664a','#ffd23f',4,['hole','Bank Run','Drops a money pit that drags cars in, then implodes.',14,'#ffd23f','Pit'],'Armoured cash truck. The cash is gone. The armour is not.',{}),
]
DIM = {'dz_lasley':(3.12,1.47),'dz_ace':(3.84,1.83),'dz_negotiator':(4.94,1.88),'dz_urban10':(4.29,1.88),'dz_eugene':(3.98,1.71),'dz_traveller':(5.18,2.34),'dz_doutrive':(4.7,1.75),
 'dz_bokaroo':(4.59,2.21),'dz_tozzo':(4.41,1.87),'dz_lolita':(3.94,1.86),'dz_trinity':(4.43,1.9),'dz_roadster':(3.74,1.82),'dz_libeccio':(3.97,1.81),'dz_palomino':(4.72,1.81),
 'dz_exterminator':(4.7,1.98),'dz_duntov':(4.54,1.82),'dz_gallo':(4.68,1.97),'dz_rancher':(4.95,1.97),'dz_flatbed':(5.27,2.0),'dz_towtruck':(5.66,2.0),'dz_nfr':(4.44,1.97),
 'dz_apx':(4.46,1.85),'dz_maureen':(4.1,1.83),'dz_md84':(6.34,2.69)}
CAB = {'hatch':([-.5,.25],.3,.25),'sedan':([-.35,.25],.25,.18),'van':([.2,.75],.06,.04),'pickup':([-.08,.4],.14,.08),'coupe':([-.42,.18],.4,.22),'muscle':([-.45,.05],.2,.15),
 'super':([-.4,.1],.5,.25),'armored':([.5,.85],.05,.03)}
# existing price -> tier pairs from cars.json, so new cars get matching kit levels
PT = [(0,0),(2000,.042),(3500,.083),(4000,.125),(5000,.167),(6500,.208),(7000,.25),(9000,.292),(11000,.333),(12000,.375),(14000,.417),(16000,.458),(20000,.5),(25000,.542),(30000,.583),(38000,.625),(45000,.667),(52000,.708),(60000,.75),(70000,.792),(120000,.833),(160000,.875),(185000,.917),(220000,.958),(260000,1)]
def tier(p):
    for (a,ta),(b,tb) in zip(PT,PT[1:]):
        if a<=p<=b: return round(ta+(tb-ta)*(p-a)/(b-a),3)
    return 1
def spec(c):
    name,base,kind,wing,price,spd,acc,grip,hp,col,stripe,size,spc,blurb,ex=c
    L,W=DIM[base];cab,nose,tail=CAB[kind]
    s=dict(name=name,l=round(L*11.5),w=round(W*12.5),nose=nose,tail=tail,cab=cab,col=col,stripe=stripe,spd=spd,price=price,hp=hp,tier=max(.05,tier(price)))
    if kind!='muscle': s['ty']=kind
    if wing: s['spoiler']=1
    s.update(ex); return s
