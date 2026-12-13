# TCP congestion control test environment

Compares Reno, CUBIC and BBR through an emulated mobile bottleneck on one Linux machine.

```
[snd] sender ──veth── [rtr] router ──veth── [rcv] receiver ("phone")
 iperf3 client         netem: delay + loss     iperf3 server
 HTTP server (10 KB)   tbf:   rate + queue     curl probes
```

## Files

| File | What it does |
| --- | --- |
| `config.sh` | Shared names, addresses, results folder |
| `00_install.sh` | Installs tools, loads kernel modules, prints versions |
| `net_up.sh` / `net_down.sh` | Build / remove the test network |
| `profiles.csv` | The network profiles (rate, RTT, loss) |
| `set_profile.sh RATE RTT LOSS BUF` | Apply one profile to the router |
| `run_test.sh CC DUR OUT` | One bulk transfer + ping and HTTP probes under load |
| `pilot.sh` | Quick check: one profile, each algorithm once |
| `run_all.sh [REPS] [DUR] [SEED]` | Full experiment, shuffled order, resumable |
| `summarize.py FOLDER` | Writes `runs.csv` (per run) and `summary.csv` (mean, std) |

## Full experiment

4 profiles x 2 buffer sizes (1 and 10 BDP) x 3 algorithms x 10 repetitions = 240 runs,
30 s each, about 3 hours.

```
sudo ./run_all.sh            # 10 reps, 30 s, seed 2026
sudo ./run_all.sh 1 5        # quick smoke test: 1 rep, 5 s
```

If it is interrupted, run the same command again: finished runs are skipped.
Results: `results/full/`.
