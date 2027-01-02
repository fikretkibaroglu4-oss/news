# Every bound in the core

Each `clamp`, `min` and `max` in `game/core/*.gd`. **Definition**: the thing itself cannot be otherwise (a share, a head). **Arithmetic**: keeps a division or logarithm defined and is not reached in a run that makes sense. **Stand-in**: a bound in place of something the core does not know yet; these are weaknesses. `python3 tools/core/limits.py` fails when this list and the code differ.
Now: 46 arithmetic, 46 definition, 10 stand-in.


## accounts.gd
| Bound | Kind | Why |
|---|---|---|
| `clampf(clean, 0.0, 1.5)` | stand-in | road money is worth up to half more than at the start when less is diverted; never more |
| `clampf(p[at["pay_tax"] + h] * clean + o[I.O_PAY_TAX + h] * clean, 0.0, MOST_TAX)` | stand-in | a tax is not below nothing; nobody declares pay that is taxed beyond nine tenths (MOST_TAX) |
| `clampf(p[at["profit_rate"]] * clean + o[I.O_TAX] * clean, 0.0, MOST_TAX)` | stand-in | the same for profit |
| `clampf(pairs / (pop * mean), 1e-4, 0.9999)` | arithmetic | log-odds of inequality exist only between 0 and 1 |
| `clampf(taken / full, 0.0, 1.0)` | definition | a share of bills paid |
| `clampf(taken / maxf(1e-6, full), 0.0, 1.0)` | definition | a share of bills paid |
| `maxf(-0.9, tob)` | arithmetic | a price stays above nothing; a tax on tobacco cannot return more than nine tenths of it |
| `maxf(-p[at["profit_rate"]], o[I.O_TAX])` | definition | a tax can be lowered to nothing, not below |
| `maxf(-p[take + 2] / p[use + 2], o[I.O_TAX + 2])` | definition | the same for customs |
| `maxf(-t0, add * clean * exp(-HIDES * absf(add) * 4.0))` | definition | the same for the tax on goods |
| `maxf(0.0, 1.0 - (1.0 - p[at["jobless"]]) * exp(OKUN * gap))` | definition | unemployment is not negative; near it prices take over (tight) |
| `maxf(0.0, 1.0 - (want - can) / full)` | definition | a share of bills paid |
| `maxf(0.0, 1.0 - maxf(-p[at["profit_rate"]], o[I.O_TAX]) / maxf(0.05, 1.0 - p[at["profit_rate"]]))` | definition | what is left of profit |
| `maxf(0.0, CoreLenders.expected(l) + CoreLenders.WORLD_RATE + risk + x[S.ODD])` | stand-in | no interest below nothing on average: money can be kept as cash. Some states paid slightly less than nothing 2015 to 2021 |
| `maxf(0.0, aim)` | definition | nobody spends less than nothing |
| `maxf(0.0, emp + x[n + S.N_KIDS + h] * child)` | definition | heads |
| `maxf(0.0, home + sold - imports + public_pay - can * (1.0 + room))` | definition | what cannot be made here because everybody works comes from abroad |
| `maxf(0.0, most - debt * (1.0 - dt / CoreLenders.TERM))` | definition | nobody lends less than nothing |
| `maxf(0.0, p[give + 3] * y0 * idx + o[I.O_ROADS])` | definition | roads are not sold back |
| `maxf(0.0, p[take + 2] / p[use + 2] + customs)` | definition | customs |
| `maxf(0.0, profit - line[1] + interest * home_part * (1.0 if x[S.TALKS] <= 0.0 else 0.0) - p[at["interest0"]] * y)` | definition | losses are not shared out to owners |
| `maxf(0.0, profit)` | definition | losses are not taxed and not shared out |
| `maxf(0.0, x[S.DEBT] + x[S.DEBT + 1])` | stand-in | a state with savings earns nothing on those that it builds up in the game; what it owns at the start earns in its other income |
| `maxf(0.002, x[n + S.N_JOBLESS])` | arithmetic | logarithm |
| `maxf(0.01, p[at["jobless"]])` | arithmetic | division; a country with fewer than one in a hundred out of work has still some to hire |
| `maxf(0.03, p[at["jobless"]])` | stand-in | room above usual output: everybody at work, and at least three points: longer hours (D) |
| `maxf(0.05, 1.0 - p[at["profit_rate"]])` | arithmetic | division |
| `maxf(1e-12, (x[S.LIVING + h] * (1.0 - wedge) + kind[h]) / heads)` | arithmetic | division or logarithm of nothing |
| `maxf(1e-6, full)` | arithmetic | division or logarithm of nothing |
| `maxf(1e-6, x[S.PAID])` | arithmetic | division or logarithm of nothing |
| `maxf(1e-9, all0)` | arithmetic | division or logarithm of nothing |
| `maxf(1e-9, debt)` | arithmetic | division or logarithm of nothing |
| `maxf(1e-9, kids)` | arithmetic | division or logarithm of nothing |
| `maxf(1e-9, l.x[S.LIVING + h] * 1e6 * l.p[at["survey"]] / heads)` | arithmetic | division or logarithm of nothing |
| `maxf(1e-9, spent)` | arithmetic | division or logarithm of nothing |
| `maxf(1e-9, sum)` | arithmetic | division or logarithm of nothing |
| `maxf(1e-9, x[S.DEBT] + x[S.DEBT + 1])` | arithmetic | division or logarithm of nothing |
| `minf(0.95, gap * OKUN / maxf(0.01, p[at["jobless"]]))` | arithmetic | division near full employment |
| `minf(1.0, jobless * p[at["idle"] + h])` | definition | a share of people |
| `minf(p[at["inflation"]], CoreLenders.ABROAD_LOSES)` | definition | debt in other people's money loses what that money loses; less where prices at home rise less, which is a simplification |
| `minf(smoke, 1.0 / (TOBACCO * (1.0 + maxf(-0.9, tob))))` | definition | nobody spends more on tobacco than all they live on |

## conditions.gd
| Bound | Kind | Why |
|---|---|---|
| `maxf(0.0, 1.0 - exp(stops[c] - p[zero + c] - x[S.Z + c]))` | definition | births: where the fall has run its course it stops, it does not turn. 73 country-decades below 1.5 children: mean change +0.02 |

## core.gd
| Bound | Kind | Why |
|---|---|---|
| `clampf(p[take] / maxf(1e-6, profit), 0.0, 1.0)` | definition | a rate of tax |
| `maxf(0.0, p[at["growth_past"]])` | stand-in | buildings of a shrinking economy are as old as those of a standing one |
| `maxf(0.0, profit - p[take])` | definition | as above |
| `maxf(0.0, spend + p[at["rate"]] * debt - x[n + S.N_TAKEN])` | definition | who has a surplus does not need to borrow |
| `maxf(0.0005, p[at["rate"]] - CoreLenders.expected(l) - CoreLenders.WORLD_RATE)` | arithmetic | logarithm: no state is thought perfectly safe |
| `maxf(1.0, (must - own) / maxf(1e-9, most - own))` | stand-in | belief: lenders are never thought more afraid than the rule. Countries where they are more trusting are listed in report.md |
| `maxf(1e-6, profit)` | arithmetic | division or logarithm of nothing |
| `maxf(1e-9, CoreServices.need(l, s_))` | arithmetic | division or logarithm of nothing |
| `maxf(1e-9, mine + others)` | arithmetic | division or logarithm of nothing |
| `maxf(1e-9, most - own)` | arithmetic | division or logarithm of nothing |
| `maxf(must, CoreLenders.believed(debt, maxf(0.0005, p[at["rate"]] - CoreLenders.expected(l) - CoreLenders.WORLD_RATE), p[at["swing"]]))` | definition | the larger of two lower bounds |
| `minf(1.0, p[at["jobless"]] * p[at["idle"] + h])` | definition | a share of people |
| `mini((v as Array).size(), r[2] if r.size() > 2 else r[1])` | arithmetic | places in a row |

## instruments.gd
| Bound | Kind | Why |
|---|---|---|
| `clampf((float(age[0]) - a) / wide, 0.0, 1.0)` | definition | part of an age group |
| `clampf((float(age[1]) + 1.0 - a) / wide, 0.0, 1.0)` | definition | part of an age group |
| `maxf(0.0, float(d.get("inspectors", 0.0)))` | definition | staff |
| `maxf(0.0, float(v) + (float(new.get("inspectors", 0.0)) if k == "add" else 0.0))` | definition | staff |
| `maxf(0.0, o[O_PLACES + s])` | definition | only what is ordered counts, not what is cut |
| `maxf(0.0, o[O_ROADS])` | definition | only what is ordered counts, not what is cut |
| `maxf(1.0, doers)` | arithmetic | division |
| `maxf(1e-9, (x[S.LIVING + h] - without[h]) * 1e6 * l.p[CoreState.at["survey"]] / x[S.NOW + h])` | arithmetic | division or logarithm of nothing |
| `maxf(1e-9, f * 5.0)` | arithmetic | division or logarithm of nothing |
| `maxf(1e-9, line)` | arithmetic | division or logarithm of nothing |
| `maxf(1e-9, x[n + S.N_PUPILS])` | arithmetic | division or logarithm of nothing |
| `maxf(o[O_PLACES + s], -there)` | definition | nobody can cut more than there is |
| `minf(1.0, o[O_COVER])` | definition | a share of pupils |
| `minf(x[S.PAID], x[n + S.N_OUTPUT] / sum)` | definition | no more can be handed out in a year than is made in one |

## lenders.gd
| Bound | Kind | Why |
|---|---|---|
| `clampf((1.0 - exp(-TERM * more)) / LOSS, 1e-6, 0.999)` | arithmetic | a probability, for the inverse of the normal distribution |
| `clampf(l.x[S.DEBT + 1] / all, 0.0, 1.0)` | definition | a share |
| `maxf(0.0, x[n + S.N_TAKEN])` | definition | nobody lends on less than nothing |
| `maxf(1e-9, most)` | arithmetic | division or logarithm of nothing |
| `maxf(best, exp(i * 0.01 * k) * (1.0 - normal(k)))` | definition | the largest |
| `minf(0.999, gain(swing * sqrt(TERM)) * exp(beyond * TERM))` | stand-in | where growth is above interest the rule has no limit at all; then lenders hold up to a thousand times a year's turn-over, which no country reaches |
| `minf(own, ABROAD_LOSES)` | definition | the same |
| `minf(wide * 100.0, 99.0)` | arithmetic | end of a table |

## people.gd
| Bound | Kind | Why |
|---|---|---|
| `maxf(0.0, r + violent)` | definition | a rate of death |
| `maxf(1.0, e)` | arithmetic | division |
| `maxf(1e-9, n0 + n1)` | arithmetic | division or logarithm of nothing |
| `maxf(1e-9, women)` | arithmetic | division or logarithm of nothing |
| `maxi(0, k - 1)` | arithmetic | places in a row |
| `minf(1.0, absf(over) / n[from])` | definition | no more can move than are there |
| `minf(1.0, l.level(0) * 0.001)` | definition | a share of births |
| `mini(k, 20)` | arithmetic | places in a row: the last age is open |

## services.gd
| Bound | Kind | Why |
|---|---|---|
| `maxf(0.0, l.p[CoreState.at["staff_need"] + s] * need(l, s) + o[CoreInstruments.O_PLACES + s])` | definition | places |
| `maxf(0.0, learn - TRAIN[s] * leaving)` | definition | only more training than usual costs extra |
| `maxf(0.0, leaving + (aimed - own - others - idle - (learn - TRAIN[s] * leaving)) / TRAIN[s])` | definition | nobody leaves training backwards |
| `maxf(0.0, want - own)` | definition | empty places |
| `maxf(0.01, built / grown)` | arithmetic | logarithm |
| `maxf(0.01, goods / grown)` | arithmetic | logarithm |
| `maxf(0.01, staff / grown)` | arithmetic | logarithm |
| `maxf(0.05, paid)` | arithmetic | logarithm: offices that get a twentieth of their money or less are all the same |
| `maxf(1e-9, p[at["built0"] + s])` | arithmetic | division or logarithm of nothing |
| `maxf(1e-9, p[at["goods0"] + s])` | arithmetic | division or logarithm of nothing |
| `maxf(1e-9, p[at["staff0"] + s])` | arithmetic | division or logarithm of nothing |
| `minf(1.0, exp(0.5 * l.x[S.OFFICE]))` | stand-in | offices better kept than at the start carry no more than they did |
| `minf(move, idle * hire)` | definition | nobody can be hired who is not there |

## state.gd
| Bound | Kind | Why |
|---|---|---|
| `maxf(1e-6, 1.0 - x[NOW + N_DEAR])` | arithmetic | division; reached only when taxes take nearly all that homes spend |

## tables.gd
| Bound | Kind | Why |
|---|---|---|
| `clampf(v / float(_of[c]), 0.001, 0.999)` | arithmetic | log-odds exist only between 0 and 1; 99.9 percent is shown as it is published |
| `maxf(_least[c], v + _plus[c])` | arithmetic | logarithm; for killings 0.3 stands for the zero that tiny countries publish in most years |

## why.gd
| Bound | Kind | Why |
|---|---|---|
| `maxf(absf(float(a)), 1.0)` | arithmetic | division |
