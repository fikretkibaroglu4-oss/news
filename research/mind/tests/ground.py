"""LOCKED except DEV. Messages that the first version of the new core can carry out (game/core/data/acts.json on claude/simulation-core, version 1), or cannot, in which case the right answer names what is missing.
Scored by program: every named argument must be there with this value, nothing else may be there. `laws`: list of laws; [] with `out`: nothing of it exists in the core yet."""
DEV = [
("Everyone over 65 gets 40 dollars a month more.",[{"act":"give","who":{"age":[66,120]},"amount":40,"unit":"dollars a month"}]),
("Hire enough nurses and doctors for five thousand more patients",[{"act":"provide","service":"health","amount":5000,"unit":"places"}]),
("smokes cost 20% more from january, thats 6 months from now",[{"act":"tax","on":"tobacco","amount":20,"unit":"percent of price","from":6}]),
("Rename the currency after my dog.",[]),
# added to DEV after the first look at the 4B model (it took "in the country" and "for a year" over from the example); C untouched
("Students aged 20 to 26 get 80 dollars a month",[{"act":"give","who":{"age":[20,26]},"amount":80,"unit":"dollars a month"}]),
("Town hospitals lose five percent, for three years",[{"act":"provide","service":"health","who":{"place":"town"},"amount":-5,"unit":"percent","until":36}]),
("If inflation goes over 12 percent, sales tax down by 1 point",[{"act":"tax","on":"goods","amount":-1,"unit":"points","only_if":[["inflation","above",12]]}]),
("More police: 3000 places.",[{"act":"provide","service":"safety","amount":3000,"unit":"places"}]),
("No child may work, 200 inspectors look after it. And imports get 2 points cheaper",[{"act":"forbid","what":"child work","inspectors":200},{"act":"tax","on":"imports","amount":-2,"unit":"points"}]),
("Make the mountains taller",[]),
]
C = [
("Kids in the villages get a hot lunch at school every day.",[{"act":"provide","service":"meals","who":{"pupils":True,"place":"country"},"amount":1,"unit":"meals a day"}]),
("Cut what we spend on roads by a third and nothing else.",[{"act":"provide","service":"roads","amount":-33,"unit":"percent"}]),
("Nobody may smoke any more, and put 900 inspectors on it.",[{"act":"forbid","what":"smoking","inspectors":900}]),
("60 dollars a month for whoever lives on less than 3 dollars a day, as long as unemployment is above 8 percent",[{"act":"give","who":{"income_below":[3,"dollars a day"]},"amount":60,"unit":"dollars a month","only_if":[["unemployment","above",8]]}]),
("Companies pay four points more on what they earn, and that goes on for two years",[{"act":"tax","on":"profit","amount":4,"unit":"points","until":24}]),
("lower the tax on wages by 2 points",[{"act":"tax","on":"pay","amount":-2,"unit":"points"}]),
("Children don't belong in factories. Ban it.",[{"act":"forbid","what":"child work"}]),
("20.000 Schulplätze mehr auf dem Land",[{"act":"provide","service":"schools","who":{"place":"country"},"amount":20000,"unit":"places"}]),
("Give the police ten percent more, and take ten percent from the hospitals for it",[{"act":"provide","service":"safety","amount":10,"unit":"percent"},{"act":"provide","service":"health","amount":-10,"unit":"percent"}]),
("Everything from abroad gets 5 points dearer at the border",[{"act":"tax","on":"imports","amount":5,"unit":"points"}]),
("Young people between 18 and 24 in the cities get 100 dollars a month until the end of next year, that's 20 months",[{"act":"give","who":{"age":[18,24],"place":"town"},"amount":100,"unit":"dollars a month","until":20}]),
("Every pensioner, so anyone from 65, gets 15 percent of a normal wage on top",[{"act":"give","who":{"age":[65,120]},"amount":15,"unit":"percent of pay"}]),
("Send a poet to every village.",[]),
("Once debt falls below 60 percent, lower the sales tax by three points.",[{"act":"tax","on":"goods","amount":-3,"unit":"points","only_if":[["debt","below",60]]}]),
("Cigarettes should cost half as much again",[{"act":"tax","on":"tobacco","amount":50,"unit":"percent of price"}]),
("Only the rich, those on more than three times the usual income, pay 6 points more on their wages",[{"act":"tax","on":"pay","who":{"income_above":[300,"percent of usual"]},"amount":6,"unit":"points"}]),
("Two meals a day for schoolchildren whose families live on under 2 dollars",[{"act":"provide","service":"meals","who":{"pupils":True,"income_below":[2,"dollars a day"]},"amount":2,"unit":"meals a day"}]),
("Hospitals get 300 million dollars a year on top, starting in half a year",[{"act":"provide","service":"health","amount":300000000,"unit":"dollars a year","from":6}]),
("Recall our ambassador from Madrid.",[]),
("Scrap the smoking rules? No. Keep them and double the fine.",[]),
]
