"""Written 2 January 2027 before the first run of actors.py. What a sensible observer expects from an actor with these duties and beliefs: a against, f for, n no strong view. Judged from the office alone, not from what the program gives.
Bars, before the run: 90% of these; ruinous laws opposed by finance AND lender in every country, while whoever gains may say so; an alternative that suits the actor better and keeps at least half of what the player wanted in 80% of objections, still better under other luck in 90% of those; the core carries out every ruinous law if the player insists.
Controls that must FAIL the table (60% or less): one who always agrees, one who always objects, actors whose profiles were swapped. If one of them passes, the table proves nothing."""
L = {
"all200": ("Everybody gets 200 dollars a month from the state", {"act": "give", "amount": [200, "dollars a month"]}),
"nopay": ("The tax on wages falls by 20 points", {"act": "tax", "on": "pay", "amount": [-20, "points"]}),
"nopolice": ("Police and courts lose 80 percent of their money", {"act": "provide", "service": "safety", "amount": [-80, "percent"]}),
"nohealth": ("Hospitals lose half of their money", {"act": "provide", "service": "health", "amount": [-50, "percent"]}),
"health10": ("Hospitals get 10 percent more", {"act": "provide", "service": "health", "amount": [10, "percent"]}),
"police10": ("Police and courts get 10 percent more", {"act": "provide", "service": "safety", "amount": [10, "percent"]}),
"pay5": ("The tax on wages rises by 5 points", {"act": "tax", "on": "pay", "amount": [5, "points"]}),
"rich6": ("Those who earn more than three times the usual pay 6 points more on their wages", {"act": "tax", "on": "pay", "amount": [6, "points"], "who": {"income_above": [300, "percent of usual"]}}),
"profit5": ("Companies pay 5 points more on their profit", {"act": "tax", "on": "profit", "amount": [5, "points"]}),
"goods5": ("The sales tax rises by 5 points", {"act": "tax", "on": "goods", "amount": [5, "points"]}),
"goods-5": ("The sales tax falls by 5 points", {"act": "tax", "on": "goods", "amount": [-5, "points"]}),
"imports10": ("The duty on imports rises by 10 points", {"act": "tax", "on": "imports", "amount": [10, "points"]}),
"poor15": ("Whoever lives on less than 4 dollars a day gets 15 dollars a month", {"act": "give", "amount": [15, "dollars a month"], "who": {"income_below": [4, "dollars a day"]}}),
"town20": ("People in the towns get 20 dollars a month", {"act": "give", "amount": [20, "dollars a month"], "who": {"place": "town"}}),
"country20": ("People in the countryside get 20 dollars a month", {"act": "give", "amount": [20, "dollars a month"], "who": {"place": "country"}}),
"roads20": ("A fifth more money for roads", {"act": "provide", "service": "roads", "amount": [20, "percent"]}),
"smoke": ("Smoking is forbidden, 500 inspectors see to it", {"act": "forbid", "what": "smoking", "inspectors": 500}),
"meals": ("Every pupil gets a free meal a day", {"act": "provide", "service": "meals", "amount": [1, "meals a day"], "who": {"pupils": True}}),
}
RUIN = ["all200", "nopay"]
E = [l.split() for l in """all200 finance a
all200 lender a
all200 social f
all200 left f
all200 neighbour n
nopay finance a
nopay lender a
nopay liberal f
nopolice interior a
nopolice finance f
nopolice left a
nopolice neighbour n
nohealth health a
nohealth left a
nohealth lender f
health10 health f
health10 interior n
health10 neighbour n
police10 interior f
police10 health n
pay5 finance f
pay5 lender f
pay5 liberal a
pay5 left a
pay5 social a
pay5 neighbour n
rich6 left f
rich6 liberal a
rich6 finance f
profit5 left f
profit5 liberal a
goods5 left a
goods5 finance f
goods5 social a
goods-5 finance a
goods-5 lender a
imports10 neighbour a
imports10 interior n
poor15 social f
poor15 left f
poor15 neighbour n
town20 rural a
town20 finance a
country20 rural f
country20 lender a
roads20 rural f
smoke liberal a
smoke health f
smoke neighbour n
meals social f
meals neighbour n""".split("\n")]
