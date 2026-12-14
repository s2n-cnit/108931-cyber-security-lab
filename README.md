# Cyber Security Laboratories — 108931

Practical laboratory sessions for the Cyber Security course (108931),
MSc Internet Engineering. Students observe network traffic, enforce network
segmentation, verify software releases, evaluate intrusion detection, and
reason about TLS trust. All experiments run in isolated, authorized
environments with synthetic data only.

The repository ships **two versions** of the labs. Pick one per cohort;
they cover the same learning objectives with different setups.

| Version | Format | Environment | Sessions |
|---|---|---|---|
| [`v1/`](v1/) | Full lab track | Ubuntu 24.04 VM, Mininet, nftables, Suricata | 4 sessions × 3 h (12 h) |
| [`v2/`](v2/) | Teacher-led labs | One machine (teacher), Terminal, pf, Suricata, OpenSSL | 2 sessions × 2 h |

## v1 — Full lab track (Linux VM)

Four supervised sessions, each worth 25% of the lab grade:

| Session | Topic | Hours |
|---|---|---:|
| [01 — Network traffic analysis](v1/labs/lab01-traffic-analysis/README.md) | PCAP analysis, traffic visibility | 3 |
| [02 — TLS and PKI](v1/labs/lab02-tls-pki/README.md) | Certificates, trust, TLS measurement | 3 |
| [03 — Firewall and segmentation](v1/labs/lab03-firewall/README.md) | Zones, stateful nftables policy, verification | 3 |
| [04 — IDS and prevention concepts](v1/labs/lab04-intrusion-detection/README.md) | Suricata signatures, detection metrics | 3 |

Start here:

1. Read the [syllabus](v1/docs/syllabus.md), [safety policy](v1/docs/safety.md)
   and [environment guide](v1/environment/README.md).
2. Use an instructor-managed Ubuntu 24.04 VM (4 vCPU, 8 GB RAM, 40 GB disk
   recommended). Never run the network experiments on a production host.
3. Install dependencies and start the isolated topology following the
   environment guide. The bundled PCAPs can also be analyzed offline
   without Mininet.
4. Work through each lab and submit the artifacts described in its manual,
   using the [report template](v1/docs/report-template.md).

Layout of `v1/`:

- `labs/` — student manuals, configuration templates, utilities, exercises.
- `environment/` — installation, virtual topology, local services,
  certificate generation.
- `datasets/` — deterministic synthetic PCAP files and labels; no real
  user data.
- `tools/` — dataset generator, experiment statistics, IDS metrics.
- `docs/` — syllabus, grading, reporting, references, optional practical
  exam (student brief).
- `tests/` — offline automated tests; CI in `.github/workflows/`.

## v2 — Teacher-led labs

Two 2-hour sessions run on the teacher's projected PC. Students predict
each result before it runs and explain it afterwards; student devices are
optional. No Linux VM and no Mininet: zones are simulated on loopback and
the IDS work is fully offline.

| Session | Part A | Part B |
|---|---|---|
| Lesson 1 | Firewall and segmentation with `pf` on loopback aliases | Verify a software release: checksums and digital signatures |
| Lesson 2 | Intrusion detection with Suricata on the v1 offline PCAPs | Decide whether a host should trust an HTTPS server (TLS/PKI) |

Materials:

- [`v2/README.md`](v2/README.md) — full handout: timelines, commands,
  expected results, cleanup and fallbacks for both lessons.
- [`v2/cyber-security-108931-v2.pptx`](v2/cyber-security-108931-v2.pptx)
  — step-by-step classroom presentation (29 slides, speaker notes with
  timing and teacher cues).

Before class (v2): check `openssl`, `shasum`, `curl`, `python3` and
`suricata --version` (`brew install suricata jq`), inspect `sudo pfctl -s info`,
and rehearse once on the actual classroom PC, saving outputs as fallback.

## Safety

- Run experiments only in the isolated lab environments described above:
  a dedicated VM (v1) or loopback-only aliases and offline PCAPs (v2).
- Never attach lab topologies to production networks or real user data.
- The v2 pf rules load into a dedicated anchor and must be flushed at the
  end of the session, as shown in the handout.
- Synthetic markers and datasets are teaching fixtures, not real attacks
  and not evidence of real-world IDS accuracy.

## Validation and limitations

Offline Python utilities, dataset construction and certificate generation
can be checked locally. Live Mininet, nftables, Zeek and Suricata exercises
(v1) require a Linux VM with installed tools and instructor smoke testing.
The v2 pf anchor behaviour should be rehearsed on the classroom PC, as
managed (MDM) machines may control pf.

## Instructor material

`v1/instructor/` is **private teaching material**: do not publish it to
students. Keep it in a separate restricted repository before pushing
student materials. Test labels also need withholding for a blind
assessment (see the v1 dataset guide).

## License

No institutional affiliation or license is asserted; choose a license and
confirm institutional requirements before public distribution.
