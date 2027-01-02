# What is judgement

Grades: **A** several good studies agree, **B** one good study or a clear pattern in published series, **C** plausible, size uncertain, **D** my judgement. Grades of links stand in `game/core/data/links.json` (6 A, 15 B, 12 C, 3 D). Below is every D outside the links: what it is, where it stands, what hangs on it.

| Judgement | Value | Where | What hangs on it |
|---|---|---|---|
| Years of training | health 4, teachers 3, police 0.75 | services.gd | how fast any expansion can be. Same for all countries: **this is why "more teachers" looks alike almost everywhere** |
| Trained people outside the trade | 15% of those in it; a tenth lose touch each year | services.gd | how much can be hired at once. Nobody publishes it for most countries |
| State pays for extra training | 0.4 of a place | services.gd | cost of expansion |
| Registration for cash | 0.75 years | instruments.gd | first year of every cash law |
| Obey a ban nobody checks | 25% | instruments.gd | first effect of bans |
| People among whom one inspector halves what is hidden | 1,500 | instruments.gd | size of every ban. Weakly supported |
| A working child brings | 0.4 of an adult | instruments.gd | cost of a ban on child work for poor homes |
| Taxes above nine tenths | nobody declares | accounts.gd | only absurd laws |
| Tax on goods: part that hides | 0.25, times rate × 4 | accounts.gd | revenue of large increases |
| Who can put off spending | 0 to 0.35 by fifth | accounts.gd | length of slumps; the mean is from a study, the spread is not |
| Room above usual output | everybody at work, at least 3 points | accounts.gd | booms |
| Rural homes poorer | 0.55 on the log-odds scale a fifth | build.py | who in the country is poor |
| Town homes live on | 10% more within the same fifth | build.py | same |
| Pay of police | 1.3 times usual, two thirds of the cost of order | build.py | size of the safety budget: **no country publishes it in the series used** |
| Teachers earn at least | 0.6 of usual pay | build.py | moves money into schools in some poor countries |
| Aid | 2/5 of what is published as grants and other revenue, nothing above 15,000 dollars a head | build.py | revenue of poor countries |
| Pensions in social protection | 0.4 to 0.6 by share of old people | build.py | **cost of ageing, the main reason why debts rise** |
| Pensions follow former pay, by the power | 0.7 | build.py | spread among the old |
| A place costs at most | 8 times usual pay | build.py | poorest countries |
| Foreigners hold, where nobody publishes it | 33% of debt | build.py | what inflation eats |

Figures nobody publishes are replaced by the middle of the 15 countries most alike in income and age; each is marked in `start.json` (`src`, third number 0) and never told to anyone. 196 countries × about 50 figures: 1,528 are stand-ins (one in six). Most often: assets of the state 111 countries, labour share 103, child work 98, social contributions 88, police 75.

Sizes of links at the ends of their ranges were tried (report, "Which signs are not known"). The judgements in this table were **not** varied one by one.
