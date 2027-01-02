"""LOCKED. Written 2 January 2027 before any run. Laws with a word that a small model may not know. The first answer is right; order is averaged out.
[law, word to look up, question, 4 answers]. Bar, before the run: looking up is worth building for understanding if it gains at least 4 of 20 over the same model without it, and a wrong article costs at most 1."""
C = [
("Introduce Kurzarbeit for the car makers.","Kurzarbeit","What happens in the car factories?",["workers work fewer hours and the state makes up part of the lost wage","the working day ends at noon for everybody by law","workers on short contracts are dismissed first","the factories make smaller cars"]),
("From now on our banknotes carry demurrage.","Demurrage","What does a holder of cash notice?",["notes that are kept lose value over time","notes earn interest when kept","notes show the head of state","notes can only be used at sea"]),
("Members of parliament are chosen by sortition.","Sortition","How does one become a member?",["by being drawn by lot","by winning most votes in a district","by being named by a party","by buying the seat"]),
("Bring back the corvée for road building.","Corvée","Who builds the roads?",["people who owe unpaid days of work","paid firms that win a contract","soldiers of foreign states","prisoners of war for wages"]),
("Give the villages their ejidos back.","Ejido","What do the villages get?",["land held and used in common by the community","their own police","old churches","the right to mint coins"]),
("Let families found a waqf free of tax.","Waqf","What is free of tax?",["property given for good to a religious or charitable purpose","a wedding feast","the sale of a family firm","a loan at interest"]),
("Qat is forbidden from Monday.","Khat","What can people no longer do?",["chew a stimulating leaf","bet on horses","wear a certain headdress","hunt a desert cat"]),
("Abolish hukou.","Hukou","What becomes easier?",["moving from village to town with full rights there","getting a divorce","opening a restaurant","importing rice"]),
("Our farmers may use the state forests in usufruct.","Usufruct","What may the farmers do?",["use and harvest the forests, but not sell or destroy them","buy the forests cheaply","cut them down and keep the land","only walk in them"]),
("Estates without heirs go to the schools by escheat.","Escheat","Whose property goes to the schools?",["that of people who die without heirs","that of people who evade tax","that of emigrants","that of convicted thieves"]),
("Old people may join a state tontine.","Tontine","Who gains most in it?",["those who live longest","those who die first","those who pay in last","the poorest"]),
("Split up the chaebol.","Chaebol","What is split up?",["large groups of firms run by one family","big farms","regiments of the guard","crowded school classes"]),
("No more seigniorage for the bank's shareholders.","Seigniorage","What do the shareholders lose?",["the profit from issuing money","fees for keeping gold","the right to noble titles","rent from buildings"]),
("End the kafala system.","Kafala system","Who gains by it?",["foreign workers bound to one employer","owners of coffee farms","students abroad","pilgrims"]),
("We will pay our nurses by capitation.","Capitation (healthcare)","What does their pay depend on?",["the number of people in their care","the number of treatments","the hours worked","exam results"]),
("Introduce usury limits like the old riba rules: no riba at all.","Riba","What is no longer allowed?",["interest on loans","loans without a contract","foreign banks","gold trade"]),
("Each region gets its own sejmik again.","Sejmik","What does each region get?",["a local assembly","a court of appeal","a university","a militia"]),
("Fields near the capital become allotments.","Allotment (gardening)","Who uses the fields?",["families who each grow vegetables on a small plot","large grain farms","the army for training","builders of flats"]),
("The head of state gets no cohabitation again: both elections on one day.","Cohabitation (government)","What is to be avoided?",["a president and a prime minister from opposing camps","unmarried couples in office","two kings at once","ministers who share a house"]),
("We return to bimetallism.","Bimetallism","What is money tied to?",["gold and silver at a fixed rate","two foreign currencies","steel and copper production","coins of two sizes"]),
]
