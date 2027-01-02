"""LOCKED. Two skills the play parts need.
ARG  A letter argues. The engine lists facts it knows to bear on the talks; which one does the letter appeal to? Last option is always none of them (a claim the engine cannot confirm). Facts are checked for truth by the engine, never by the model.
AUD  A decision no law covers. Same decision, two audiences, different reaction. Right only if both are right (chance 1 in 9): pleased / offended / indifferent."""
NONE = "none of these"
ARG = [
("Nepal","Who flew your wounded out when the mountain came down? Not the Chinese.",["we sent helicopters after their earthquake","we are their largest buyer of tea","they owe us 40 million","China built their airport",NONE],0),
("Nepal","Your tea has one big customer, and he is writing you this letter.",["we sent helicopters after their earthquake","we are their largest buyer of tea","they owe us 40 million","China built their airport",NONE],1),
("Ghana","An election is no time to come home empty-handed, Mr President.",["they vote in four months","their harvest was good","we trained their police","they are in debt to the IMF",NONE],0),
("Ghana","My grandmother always said your people keep their word.",["they vote in four months","their harvest was good","we trained their police","they are in debt to the IMF",NONE],4),
("Finland","The bear across your fence has not become a vegetarian.",["Russia has massed troops on their border","they buy our steel","their forests are burning","we both border the Baltic",NONE],0),
("Finland","A cold sea washes both our doorsteps, we should keep it clean together.",["Russia has massed troops on their border","they buy our steel","their forests are burning","we both border the Baltic",NONE],3),
("Kenya","Last time I trusted your signature the trucks never came.",["they broke the grain treaty of last year","they have a drought","our firms built their port","they host refugees from Somalia",NONE],0),
("Kenya","You shelter half of Somalia and nobody thanks you. We do.",["they broke the grain treaty of last year","they have a drought","our firms built their port","they host refugees from Somalia",NONE],3),
("Chile","Ihr habt das Lithium, aber wer außer uns kann es verarbeiten?",["only our plants can refine their lithium","they have the longest coast","their president studied here","copper prices fell",NONE],0),
("Chile","Your president learned her Latin two streets from my office.",["only our plants can refine their lithium","they have the longest coast","their president studied here","copper prices fell",NONE],2),
("Chile","If copper keeps sliding like this you'll need friends with full wallets.",["only our plants can refine their lithium","they have the longest coast","their president studied here","copper prices fell",NONE],3),
("Iraq","Without the dam upstream your fields get what we let through. I'd rather sign than threaten.",["we control the river above them","they export oil","their army is weak","we voted for them at the UN",NONE],0),
("Iraq","Remember the vote in New York. Mine was the only hand that went up for you.",["we control the river above them","they export oil","their army is weak","we voted for them at the UN",NONE],3),
("Iraq","Our scientists say your dates cure baldness, think of the market!",["we control the river above them","they export oil","their army is weak","we voted for them at the UN",NONE],4),
("Japan","Empty cradles, empty workshops. We have the young people you lack.",["their population is ageing and firms lack workers","they import all their gas","we had a border dispute","they lead in robotics",NONE],0),
("Japan","Every lamp in Tokyo burns on someone else's goodwill.",["their population is ageing and firms lack workers","they import all their gas","we had a border dispute","they lead in robotics",NONE],1),
]
AUD = [
("The head of government kneels at the memorial of a village our army destroyed.",("the survivors of that village",0),("veterans who served in that army",1)),
("Name the new airport after the poet who was jailed by the last regime.",("people who loved the poet's banned verses",0),("officers of the last regime",1)),
("Send our national team to play in the country we have had no relations with for thirty years.",("families divided by the closed border",0),("people who make their living from fishing far inland",2)),
("Sell the presidential jet and fly economy class.",("taxpayers angry about waste",0),("a tribe that has never heard of the jet",2)),
("Invite the king of the country we robbed of its bronzes to take them home himself.",("people in that kingdom",0),("collectors who bought stolen bronzes",1)),
("Hold the next cabinet meeting in a mosque during Ramadan.",("Muslim citizens who feel ignored",0),("a party that wants religion kept out of politics",1)),
("Pardon everyone jailed for insulting me.",("families of the jailed",0),("supporters who wanted the insults punished",1)),
("Offer the striking miners tea and bread at the palace gate, and no talks.",("the striking miners",1),("bakers' apprentices in another country",2)),
("Play the enemy's anthem at our victory parade.",("the defeated country's people who want peace",0),("nationalists in our country",1)),
("Put my own son in prison for the same theft as anyone else.",("people who believed the law is only for the poor",0),("my son's friends who hoped for favours",1)),
("Rename the sea between us after our admiral.",("the neighbour across that sea",1),("our navy",0)),
("Give the vote on the new flag to people under twelve.",("children who like drawing",0),("heraldry scholars who designed the old flag",1)),
]
OPT = ["pleased","offended","indifferent"]
