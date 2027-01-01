import json
G={
"low_paid":["Low earners","Live from one pay to the next. Prices and jobs decide their vote.",[-0.6,0.05],0.55,{"inflation":1.5,"unemployment":1.4,"growth":0.8,"balance":0.3}],
"workers":["Workers","Employees with a steady job and an average wage.",[-0.3,0.1],0.68,{"inflation":1.1,"unemployment":1.3,"growth":1.0,"balance":0.8}],
"middle":["Professionals","Well educated, mostly in cities. They mind corruption and rights as much as their wallet.",[0.1,-0.45],0.78,{"inflation":0.8,"unemployment":0.7,"growth":1.1,"balance":1.4,"integrity":1.5,"freedom":1.6}],
"small_firms":["Business owners","From market stalls to family firms. They want customers, low taxes and order.",[0.65,0.15],0.72,{"inflation":0.8,"unemployment":0.4,"growth":1.7,"balance":1.5,"stability":1.3}],
"officials":["Public employees","Teachers, nurses, clerks and police. The state pays them, and they know when it is short of money.",[-0.3,-0.15],0.76,{"inflation":1.0,"unemployment":0.6,"growth":0.8,"balance":0.9,"integrity":1.1}],
"pensioners":["Pensioners","Live from a fixed income, and vote more often than anyone else.",[-0.05,0.4],0.8,{"inflation":1.3,"unemployment":0.3,"growth":0.7,"balance":1.1,"stability":1.4}],
"rural":["Rural people","Farmers and villages. They feel far from the capital.",[0.1,0.55],0.66,{"inflation":1.0,"unemployment":0.9,"growth":0.9,"balance":0.8,"stability":1.1}],
"young":["Young people","Look for a first job and a first home. Many stay at home on election day.",[-0.2,-0.55],0.46,{"inflation":0.9,"unemployment":1.9,"growth":1.1,"balance":0.5,"freedom":1.4}]}
groups={k:dict(title=v[0],text=v[1],at=v[2],turnout=v[3],cares=v[4]) for k,v in G.items()}
# How an effect on approval spreads: weights by group, 1 where nothing is said. They are scaled so that the whole stays what the decision says.
# A group with the opposite sign is for what the rest is against.
felt={
"income_tax":dict(low_paid=.4,workers=1.2,middle=1.8,small_firms=1.7,officials=1.1,pensioners=.4,rural=.8,young=.6),
"business_tax":dict(small_firms=4,low_paid=-.4,workers=.4,middle=1,officials=.2,young=.2),
"sales_tax":dict(low_paid=1.7,pensioners=1.3,small_firms=1.3,middle=.6),
"wealth_tax":dict(small_firms=-2.5,middle=.3,low_paid=2,workers=1.6,officials=1.4,young=1.6,rural=.9),
"tariffs":dict(workers=.6,small_firms=1.4,middle=1.6,rural=.5),
"investment":dict(workers=1.4,rural=1.4,pensioners=.7),"research":dict(middle=2.5,young=1.8,low_paid=.4,rural=.4,pensioners=.5),
"energy":dict(rural=.3,young=1.9,middle=1.5,low_paid=.8),"green":dict(young=2.2,middle=1.8,rural=-.6,low_paid=.5),
"health":dict(pensioners=2,low_paid=1.3,small_firms=.5,officials=1.3,young=.6),"schools":dict(young=1.9,officials=1.8,workers=1.1,pensioners=.3,middle=1.2),
"universities":dict(young=3.2,middle=1.6,rural=.3,pensioners=.2,low_paid=.5),"pensions":dict(pensioners=4.5,low_paid=.9,workers=.8,young=.1,small_firms=.3,middle=.5),
"support":dict(low_paid=3.2,young=1.2,pensioners=.8,small_firms=-.5,middle=.3),"families":dict(workers=1.6,young=1.6,low_paid=1.5,pensioners=.3,small_firms=.5),
"housing":dict(young=2.4,low_paid=1.9,workers=1.1,rural=.3,pensioners=.4,small_firms=.4),"transport":dict(young=1.6,middle=1.4,rural=.4),
"migration":dict(rural=1.8,pensioners=1.6,workers=1.3,middle=.2,young=-.2,small_firms=.3),"oversight":dict(middle=2,small_firms=1.2,low_paid=.7,officials=.6),
"liberties":dict(young=2,middle=2.2,rural=.2,pensioners=.4),"rights":dict(young=2,middle=2.2,rural=.2,pensioners=.4),
"pay":dict(officials=5.5,small_firms=-.4,low_paid=.6,pensioners=.5),"defence":dict(rural=1.7,pensioners=1.6,young=.2,middle=.8),
"policing":dict(pensioners=1.8,rural=1.4,small_firms=1.5,young=.1),"food":dict(low_paid=2.2,pensioners=1.3,middle=.4,small_firms=.5),
"fuel":dict(rural=1.9,low_paid=1.3,workers=1.3,young=.5,middle=.6),"farms":dict(rural=5,low_paid=.7,middle=.3,young=.3),
"labour":dict(workers=2,low_paid=1.8,small_firms=-2.2,pensioners=.4),"jobs":dict(young=2.2,low_paid=1.8,workers=1.3,pensioners=.3),
"credit":dict(middle=1.4,workers=1.2,young=1.3),"firms":dict(small_firms=4,rural=1.1,officials=.3,low_paid=.5),
"care":dict(pensioners=3.2,middle=.8,young=.3),"online":dict(young=2.2,middle=1.4,pensioners=.3),"tobacco":dict(low_paid=1.6,workers=1.2,middle=.3),
"justice":dict(pensioners=1.4,middle=1.3,young=.6)}
# Where a decision stands: [the market against the state, tradition and order against openness], each from -1 to 1. "up" is meant.
stands={"levers":{"income_tax":[-.6,0],"business_tax":[-.7,0],"sales_tax":[.2,0],"tariffs":[-.3,.5],"investment":[-.3,0],"research":[0,-.3],"clean_energy":[-.3,-.6],"health":[-.6,0],"schools":[-.5,-.2],"pensions":[-.4,.3],"support":[-.8,-.1],"immigration":[0,-.9],"oversight":[0,-.4],"liberties":[.1,-.9],"public_pay":[-.6,0],"defence":[.1,.6],"policing":[.1,.7],"intelligence":[0,.6]},
"policies":{"fuel_relief":[-.3,.2],"tighten_money":[.5,.1],"stimulus":[-.5,0],"spending_cuts":[.8,.1],"wealth_tax":[-.9,-.1],"business_tax_cut":[.9,.1],"infrastructure":[-.3,0],"jobs_scheme":[-.6,0],"small_business":[.5,.1],"privatise":[.9,0],"diversify":[.1,0],"renewables":[-.3,-.6],"farm_support":[-.2,.5],"health":[-.6,0],"education":[-.4,-.2],"cash_transfers":[-.8,-.1],"pension_reform":[.7,.1],"housing":[-.5,-.1],"immigration_open":[.1,-.9],"border_limits":[0,.9],"anti_corruption":[0,-.3],"police_reform":[0,-.5],"emergency_powers":[0,.9],"media_freedom":[0,-.8],"media_control":[0,.9],"decentralise":[.1,-.2],"digital_state":[.1,-.2],"defence_up":[.1,.6],"defence_down":[-.2,-.5],"intelligence":[0,.6],"disaster_ready":[-.1,0],"veterans":[-.1,.5],"fra_decentralise":[.1,-.2],"usa_health":[-.9,-.2],"deu_papers":[.3,-.1],"jpn_hours":[-.5,-.2],"ind_courts":[0,-.1],"bra_tax":[.2,0],"nga_power":[.4,0],"chn_hukou":[-.2,-.5]},
"measures":{"wealth_tax":[-.9,-.1],"fuel_prices":[.2,-.4],"food_prices":[-.6,.1],"minimum_wage":[-.8,0],"working_hours":[-.6,-.1],"unions":[-.8,-.1],"housing":[-.5,-.1],"rent":[-.8,-.1],"families":[-.4,.4],"universities":[-.3,-.4],"transport":[-.4,-.3],"farming":[-.2,.5],"nature":[-.3,-.6],"pollution":[-.3,-.6],"nuclear_power":[.2,.3],"oil_gas":[.5,.4],"tourism":[.4,0],"small_business":[.5,.1],"banks":[-.7,0],"tech":[.3,-.2],"online":[-.2,.3],"elections":[0,-.6],"regions":[.1,-.2],"civil_service":[-.4,0],"privatise":[.9,0],"drugs":[0,.8],"alcohol_tobacco":[-.2,.4],"guns":[.1,.6],"prisons":[0,.7],"conscription":[-.1,.8],"equality":[-.2,-.9],"culture":[-.4,-.4],"disasters":[-.1,0],"roads":[-.1,.2],"broadband":[-.1,-.1],"space":[0,.1],"care":[-.5,.1],"cyber":[0,.2],"animals":[-.2,-.5],"integration":[-.2,-.6],"lobbying":[-.3,-.4],"household_debt":[-.5,0],"emergency":[0,.9],"amnesty":[0,-.5],"nuclear_weapons":[.1,.8],"foreign_aid":[-.2,-.7],"interest":[.5,.1],"spending":[-.7,0],"jobs":[-.6,0],"pension_age":[.7,.1],"courts":[0,-.3],"basic_income":[-.9,-.4]}}
# Who keeps a government in place where no free vote does.
pillars={
"army":{"title":"The army","text":"Officers want pay, equipment and order, and no war that is being lost.","cares":{"stability":1.2,"milex":1.5},"at":[0.1,0.7]},
"circle":{"title":"The ruling circle","text":"Those who share power want to keep it, and what comes with it.","cares":{"growth":0.9,"stability":1.0,"freedom":-1.0,"integrity":-0.7},"at":[0.2,0.5]},
"clergy":{"title":"The clergy","text":"Religious leaders judge whether the country keeps to its faith.","cares":{"stability":0.8,"freedom":-0.8},"at":[-0.1,0.95]},
"owners":{"title":"Large owners","text":"Those who own the big firms want contracts, calm and a way to the world market.","cares":{"growth":1.6,"stability":0.8,"inflation":0.6},"at":[0.8,0.2]},
"streets":{"title":"The streets","text":"Nobody asks the people, but enough of them together end a government.","cares":{"inflation":1.6,"unemployment":1.4,"growth":0.8},"at":[-0.4,0.0]}}
json.dump({"groups":groups,"felt":felt,"stands":stands,"pillars":pillars},open("data/content/voters.json","w"),ensure_ascii=False,separators=(",",":"),indent=None)
L=json.load(open("data/content/levers.json"));P=json.load(open("data/content/policies.json"));M=json.load(open("data/content/measures.json"))
for a,b in(("levers",L),("policies",P),("measures",M)): print(a,set(b)^set(stands[a]))
I=json.load(open("data/content/impact.json")); print(set(felt)-set(I["channels"]), set(I["channels"])-set(felt))
