## 5. Memory and speed

MEMORY_TABLE

## 6. Recommended approach

**The game must be complete without a model. The model saves typing; it is never the only way, and never the last word.**

```
player's words ──► reader (model): fills slots with words of the message ──► plain checks: numbers, unless / only if / until, both sides of a deal
                                                                                   │
   form without model ───────────────► slots ◄── one click per slot to mend ───────┘
                                         │
                     view.ontology: words → bases, groups, acts, places          (search in lists, small network of today, no free text)
                                         │
                     view.draft: counted, four answers, questions                (engine only)
                                         │
                     law as the game understood it, in plain words ── player confirms ──► command.propose
facts ──► voice: sentences written by hand with gaps, several per mood; no model
```

| Task | Who | Why |
|---|---|---|
| Find who, what, how much, when, unless | model, then player | The best it can do here, and a wrong slot is visible and cheap to mend |
| Which act (give, tax, forbid …) | model proposes, shown as the first slot | Often wrong; decides everything |
| Which base or group is meant | engine's lists, model only picks among few | A closed list cannot be invented |
| Direction, size, winners, losers, cost | **engine** | Models say "worse" almost always |
| Is something unclear? | **engine**: only if a slot is empty that the calculation needs, or two readings give clearly different results | Models would question nearly every clear case |
| Value of an offer, consent, counter-offer | **engine** (`research/talks`) | |
| Terms and argument in a letter | model, then shown before sending | |
| Voice of ministers, parties, states | **engine**: written sentences with gaps, chosen by character, mood and what was said before | Small models invent claims and have no character; numbers alone can be checked, claims cannot |
| Ideas for laws | engine composes from acts, bases, groups; model may word them | Fits the country; models gave poor ideas |

**Why not wait for a better model?** Since a better one fits in the same place: it changes how often the player has to mend a slot, nothing else. The interface stays.

**Reading back.** The law is shown as a sentence built from the slots, never as the model's own words. So what the player confirms is exactly what will be calculated.

### Next experiment, if the owner allows a small one
Train for the new, size-free reading, with the sentence types found here (who gives and who gets, exceptions, later conditions, changes to a draft). Stop rule fixed before: 2,000 examples, one pass, one evening of this machine; new unseen messages, written first. Continue only if at least 80% of messages need no mending (today 10 to 17 of 36 are right as they come) and wrong readings without any visible sign stay below 3%. Otherwise the form stays the main way, and the model an aid.

## 7. Limits of this evaluation

- Small sets (20 to 60 per part). Differences below about 7 of 30 may be chance. One person wrote the cases, the gold answers and the verdicts; prompts are mine, the same for all models, not tuned for any.
- All in English, by someone who writes carefully. Real players make typing errors and mix languages.
- Linux, four cores of a server processor, no graphics card. **Windows, macOS, ARM and a really weak PC were not tested.** The release of llama.cpp has libraries for old processors; that they run well there is an assumption.
- The messages in `research/ai` are seen from now on. New ones are needed for every decision.
