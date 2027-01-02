"""Part E, LOCKED except DEV. Consequences. Each activity under two opposite laws; `up`: what happens to the condition when there is MORE of the activity (+1 condition rises, -1 falls, 0 hardly any link).
A system is right on a pair if it gives the right direction for both laws. Conditions are worded as quantities, so that "rises" never means "good". Chance of a pair: 1 in 9 when answering at random, 1 in 2 once the sign of the link is known.
[activity (words, no judgement), law with more of it, law with less of it, condition, up]"""
DEV = [
("using a phone at the wheel","Drivers may hold their phone again","Whoever holds a phone at the wheel walks home","deaths on the roads",1),
("free school breakfasts","Every primary school serves breakfast","The breakfast in schools is done away with","hunger among children",-1),
("bribes to building inspectors","Inspectors need no longer declare presents","Inspectors who take an envelope lose their pension","houses that collapse in an earthquake",1),
("street lighting at night","Street lamps burn until dawn","Lamps go out at eleven","the price of wheat",0),
("private lessons by teachers for their own pupils","Teachers may sell lessons to the children they mark","No teacher may take money from a pupil they mark","the gap between rich and poor pupils",1),
("night buses","Buses run all night in every town","The last bus leaves at nine","people driving home drunk",-1),
]
C = [
("loans at very high interest to poor people","Lenders may ask whatever interest they like","Nobody may ask more than ten percent a year from a borrower","families who lose their home to debt",1),
("burning rubbish in the open","Villages may burn their rubbish again","An open rubbish fire costs the burner a week's wage","children with asthma",1),
("nurses visiting new mothers at home","A nurse calls on every mother in the first month","Home visits after a birth are ended","babies who die in their first year",-1),
("fishing with fine nets","Nets of any mesh may be used","Nets that catch young fish are cut up on the quay","fish left in the sea in ten years",-1),
("judges paid by the case they close","Judges earn a fee for every case they close","Judges get a fixed salary, whatever they close","time a court takes to close a case",-1),
("beehives kept on city roofs","Anyone may keep bees on a roof","Bees are banned from the towns","interest the state pays on its debt",0),
("sugar in soft drinks","Makers may sweeten drinks as they please","No drink may hold more sugar than an apple","people with diabetes",1),
("anonymous letter boxes for reports of bribery","A box for unsigned reports hangs in every office","Unsigned reports of bribery are no longer opened","money lost to corruption",-1),
("soldiers sent home early","Conscripts serve six months instead of eighteen","Conscripts serve an extra year","trained soldiers ready to fight",-1),
("foreign doctors whose diplomas are accepted","Any doctor's diploma counts here, wherever it is from","Doctors trained abroad have to study again from the start","weeks a patient waits for a doctor",-1),
("guns kept at home","Every adult may keep a rifle at home","Rifles are kept at the club, not at home","suicides that succeed",1),
("letting flats to tourists by the night","Every flat may be let by the night","No flat may be let for less than three months","rents in the old town",1),
("trees along city streets","Ten thousand trees are planted along the streets","The street trees are felled for parking","heat inside flats in August",-1),
("girls married before eighteen","Parents may marry a daughter at fifteen","Nobody marries before eighteen, whatever the parents say","women who can read",-1),
("coins struck with the head of state on them","New coins show the head of state","The head of state vanishes from all coins","accidents in factories",0),
("rent rises between two tenants","A landlord may ask any rent from a new tenant","A new tenant pays what the last one paid","flats built by private builders",1),
("imports of second-hand clothes","Old clothes from abroad come in without duty","No used clothes may enter the country","work for local tailors",-1),
("shifts of more than twenty hours for young doctors","Hospitals may plan shifts as long as they need","No doctor works longer than twelve hours at a stretch","mistakes in operations",1),
("newspapers owned by the state","The state buys the three largest papers","The state sells every paper it owns","scandals of the government that become known",-1),
("grandparents paid to look after children","Grandparents get a wage for minding grandchildren","The wage for grandparents who mind children ends","mothers in paid work",1),
("fences between farms and the national park","The park gets a fence around it","The fence around the park comes down","fields trampled by elephants",-1),
("chess taught in schools","Chess is taught in every school","Chess is struck from the timetable","the price of petrol",0),
("sewage let into the river without treatment","Towns may let their sewage into the river","No town lets a drop of sewage into the river untreated","people with cholera downstream",1),
("prisoners learning a trade","Each prisoner learns a trade before release","The workshops in prisons are closed","released prisoners who are caught again",-1),
]
