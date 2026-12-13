# Results

## Start here

- [full/summary.csv](full/summary.csv): one row per scenario, mean and standard deviation over 10 repetitions
- [full/runs.csv](full/runs.csv): one row per test run (240 runs)
- [full/manifest.csv](full/manifest.csv): run order and network settings of each run

## Raw files

Each run produces five files, named `<profile>_buf<buffer>_<algorithm>_r<repetition>_*`:

| File | Content |
| --- | --- |
| `_iperf.json` | iperf3 output: throughput and retransmissions |
| `_ping_idle.txt` / `_ping_load.txt` | ping RTT without and during the bulk transfer |
| `_http_idle.txt` / `_http_load.txt` | response times of 10 KB HTTP requests (seconds) |

## Folders

- `full/`: full test round, 30 s transfers, 10 repetitions
- `smoke_5s/`: initial smoke test, 5 s transfers, 1 repetition (not used for conclusions)
