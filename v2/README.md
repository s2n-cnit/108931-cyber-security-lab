# Cyber Security 108931 (v2)
## Practical Laboratory Lessons — Instructor and Student Guide

### Course overview

These two lessons introduce four fundamental cybersecurity concepts through practical, controlled experiments.

| Module    | Topic                              | Main question                                               |
| --------- | ---------------------------------- | ----------------------------------------------------------- |
| Lesson 1A | Firewalls and network segmentation | Who is allowed to communicate with whom?                    |
| Lesson 1B | Checksums and digital signatures   | How can we verify that software is authentic and unchanged? |
| Lesson 2A | Intrusion Detection Systems (IDS)  | How can we detect suspicious network activity?              |
| Lesson 2B | HTTPS, TLS, and PKI                | How can a client decide whether to trust a server?          |

Each lesson lasts **120 minutes**, including a 10-minute break.

All experiments use local services, simulated network environments, or previously captured traffic.
Once the classroom environment and required datasets have been prepared, the lessons can be conducted offline.

---

# Before Starting: Classroom Preparation

## Teaching approach

The lessons are designed around interactive demonstrations and student participation.

For each experiment:

1. **Predict:** Students work in pairs and predict what will happen before a command is executed.
2. **Execute:** The instructor or a student runs the command in Terminal.
3. **Observe:** Students compare the actual result with their predictions.
4. **Explain:** One pair explains why the experiment succeeded or failed.
5. **Record:** A rotating student recorder writes the observations on the board.

Students can follow the demonstrations using their own computers, but individual devices are optional.

The emphasis is on understanding *why* something happens, rather than simply executing commands.

## Required software

The laboratory environment is based on macOS (and Linux) and uses the following tools:

- **Terminal:** Runs commands and scripts.
- **OpenSSL:** Creates keys, certificates, and digital signatures.
- **shasum:** Computes and verifies file checksums.
- **curl:** Makes HTTP and HTTPS requests.
- **Python 3:** Runs local test servers.
- **pf:** The packet-filtering firewall included with macOS.
- **Suricata:** Detects suspicious traffic in network captures.
- **jq:** Extracts information from JSON files.
- **Wireshark or tshark:** Inspects individual network packets and flows.

Before class, open Terminal and verify the software:

```bash
openssl version
shasum --version
curl --version
python3 -c 'import ssl; print(ssl.OPENSSL_VERSION)'
suricata --version
sudo pfctl -s info
```

Some versions of `shasum` do not support `--version`.
In this case, simply verify that `shasum -a 256` works on a test file.

If Suricata and jq are missing, install them using Homebrew:

```bash
brew install suricata jq
```

**Instructor note:** Test the demonstrations on the actual classroom computers before the lesson.
In particular, pf configurations can differ, and loading rules into an anchor does not automatically guarantee that the anchor is evaluated.
The active ruleset must reference it, and loopback filtering must not be bypassed.

---

# Lesson 1 — Network Access Control and Software Authenticity

**Duration:** 120 minutes

## Learning objectives

By the end of Lesson 1, students should be able to:

- Explain the purpose of firewalls and network segmentation.
- Understand the default-deny principle.
- Distinguish between allowed and blocked network connections.
- Explain how stateful packet filtering works.
- Calculate and verify a SHA-256 checksum.
- Explain the limitations of checksums.
- Verify a digital signature using a public key.
- Distinguish between controlling network access and verifying authenticity.

## Lesson schedule

| Time        | Activity                                           |
| ----------- | -------------------------------------------------- |
| 0–5 min     | Introduction: network access and data authenticity |
| 5–55 min    | Part A — Firewalls and segmentation with pf        |
| 55–65 min   | Break                                              |
| 65–115 min  | Part B — Checksums and digital signatures          |
| 115–120 min | Exit ticket and conclusions                        |

## Lesson 1A — Firewall and Network Segmentation with pf

**Duration:** 50 minutes

### 1. Introduction: Why do we need network segmentation?

A firewall controls which network communications are allowed and which are blocked.

For example, consider an organization with three types of servers:

- A **web server** accessible to external users.
- An **application server** that should only receive requests from the web server.
- A **management interface** that should only be accessible to administrators.

Without access restrictions, an external user might be able to connect directly to internal services.

Network segmentation reduces this risk by restricting communications between different parts of the network.

The fundamental question is:

**Which devices should be allowed to communicate, and through which services?**

### 2. Lab scenario: Four simulated network zones

We will simulate four network zones on a single computer using different loopback IP addresses.

The loopback interface (`lo0`) allows a computer to communicate with itself without sending traffic to an external network.

| Zone               | IP address  | Purpose                                  |
| ------------------ | ----------- | ---------------------------------------- |
| External (EXT)     | `127.0.0.2` | Simulates an external client             |
| DMZ / Web          | `127.0.0.3` | Simulates a public web server            |
| Internal / App     | `127.0.0.4` | Simulates an internal application server |
| Management / Admin | `127.0.0.5` | Simulates an administrator               |

The web and application servers will provide simple TCP services.

We will use the following ports:

| Port | Service | Meaning                          |
| ---- | ------- | -------------------------------- |
| 8443 | Web     | Simulated web service            |
| 8080 | App     | Internal application service     |
| 2222 | Admin   | Simulated administrative service |

Port 2222 represents an administrative connection, similar to SSH, but **the exercise does not run a real SSH server**.
All listeners are simple Python TCP services, including the service on port 8443, which uses plaintext HTTP.

### 3. Define the security policy

The organization wants to enforce these rules:

1. External clients may access the web service on port 8443.
2. The web server may access the application server on port 8080.
3. Administrators may access the web and application servers on port 2222.
4. Established connections must be allowed to receive their corresponding replies.
5. All other communications between the simulated zones must be denied.

This follows the **default-deny principle**:

> Deny communications unless they are explicitly authorized.

For this laboratory, default deny applies to the specific simulated inter-zone TCP flows covered by the rules, not to every possible network connection on the computer.

### 4. Activity schedule

| Time      | Activity                                                           |
| --------- | ------------------------------------------------------------------ |
| 5–15 min  | Explain zones, default deny, and stateful filtering                |
| 15–25 min | Start simulated services and test connectivity                     |
| 25–40 min | Create and load firewall rules                                     |
| 40–52 min | Verify allowed/denied connections and inspect firewall information |
| 52–55 min | Cleanup and limitations                                            |

### 5. Step 1 — Configure loopback addresses

We will use four addresses belonging to the loopback network.

Open Terminal and execute:

```bash
sudo ifconfig lo0 alias 127.0.0.2
sudo ifconfig lo0 alias 127.0.0.3
sudo ifconfig lo0 alias 127.0.0.4
sudo ifconfig lo0 alias 127.0.0.5
```

These addresses allow us to simulate four different network zones using a single computer.

Check the configuration:

```bash
ifconfig lo0
```

You should see the loopback interface and the configured addresses.

**Important:** These aliases normally remain available until they are explicitly removed or the computer restarts.

They can later be removed using:

```bash
sudo ifconfig lo0 -alias 127.0.0.X
```

Replace `X` with the appropriate address suffix.

### 6. Step 2 — Start the simulated servers

Create a Python file named `lab1_servers.py`.

Copy the following code:

```python
import socket
import threading

SERVICES = [
    ("127.0.0.3", 8443, "web"),
    ("127.0.0.4", 8080, "app"),
    ("127.0.0.3", 2222, "web-admin"),
    ("127.0.0.4", 2222, "app-admin"),
]


def serve(ip, port, name):
    s = socket.socket()
    s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    s.bind((ip, port))
    s.listen(5)

    print("listening", name, ip, port, flush=True)

    while True:
        c, a = s.accept()

        response = (
            f"HTTP/1.1 200 OK\r\n"
            f"Content-Length: {len(name)}\r\n"
            f"\r\n{name}"
        )

        c.sendall(response.encode())
        c.close()


for ip, port, name in SERVICES:
    threading.Thread(
        target=serve,
        args=(ip, port, name),
        daemon=True
    ).start()

threading.Event().wait()
```

Run the script:

```bash
python3 lab1_servers.py
```

The program creates four TCP listeners.

Each listener accepts a connection and returns a short response identifying the service.

Expected startup messages include:

```text
listening web 127.0.0.3 8443
listening app 127.0.0.4 8080
listening web-admin 127.0.0.3 2222
listening app-admin 127.0.0.4 2222
```

Leave this Terminal window open.

Open a second Terminal window for the remaining experiments.

### 7. Step 3 — Test connectivity before enabling the laboratory rules

Before applying the firewall policy, we need to understand the initial behavior.

**Question for students:** Which connections do you expect to succeed?

Run:

```bash
curl --noproxy '*' --interface 127.0.0.2 http://127.0.0.3:8443
```
where `--noproxy '*'` disables proxy usage and `--interface` specifies the source address.

This command simulates an external client connecting to the web server.

Now test an external client connecting to the internal application server:

```bash
nc -s 127.0.0.2 -z -w 2 127.0.0.4 8080
echo $?
```

Finally, test administrative access:

```bash
nc -s 127.0.0.5 -z -w 2 127.0.0.4 2222
echo $?
```

The commands use two different tools.

**curl** makes an HTTP request. The `--interface` option chooses the source address.

**nc** (Netcat) tests whether a TCP connection can be established.
The `-s` option selects the source address, `-z` checks connectivity without exchanging application data, and `-w 2` sets a timeout.

The value printed by `echo $?` is the exit status of the previous command:

- `0` generally indicates success.
- A nonzero value indicates failure.

**Expected baseline:** Assuming no existing security policy blocks these flows, all three connections should succeed.

This demonstrates why a restrictive firewall policy is needed.

### 8. Step 4 — Create firewall rules

Now we will define the allowed communications.

Create a file named `lab1.pf`:

```pf
ext   = "127.0.0.2"
web   = "127.0.0.3"
app   = "127.0.0.4"
admin = "127.0.0.5"

pass quick on lo0 proto tcp from $ext \
    to $web port 8443 keep state

pass quick on lo0 proto tcp from $web \
    to $app port 8080 keep state

pass quick on lo0 proto tcp from $admin \
    to { $web $app } port 2222 keep state

block drop quick on lo0 proto tcp \
    from { $ext $web $app $admin } \
    to { $web $app }
```

#### Understanding the rules

Consider the first rule:

```pf
pass quick on lo0 proto tcp from $ext \
    to $web port 8443 keep state
```

It means:

- `pass`: Allow the connection.
- `quick`: Stop evaluating later rules when this rule matches.
- `on lo0`: Apply the rule to the loopback interface.
- `proto tcp`: Match TCP traffic.
- `from $ext`: The source is the external zone.
- `to $web port 8443`: The destination is the web service.
- `keep state`: Track the connection so that corresponding reply packets are allowed.

The second rule allows the web server to contact the internal application server.

The third rule allows administrators to access the simulated administrative services.

The final rule is:

```pf
block drop quick on lo0 proto tcp \
    from { $ext $web $app $admin } \
    to { $web $app }
```

It blocks remaining matching connections to the web and application zones.

#### Stateful filtering

A stateful firewall remembers permitted connections.

For example, when the external client is allowed to connect to the web server, the firewall also permits the corresponding reply traffic.

Without stateful filtering, reply traffic might require additional explicit rules.

### 9. Step 5 — Load the firewall rules

We will use a dedicated pf anchor named `lab1`.

An anchor is a named section of firewall rules. It helps organize a ruleset separately from other firewall configurations.

Load the laboratory rules:

```bash
sudo pfctl -a lab1 -f lab1.pf
```

If pf was disabled, enable it:

```bash
sudo pfctl -E
```

If this command returns an enable token, save it for cleanup.

Inspect the loaded rules:

```bash
sudo pfctl -a lab1 -s rules -v
```

**Instructor note:** Before expecting the rules to affect traffic, verify that `lab1` is referenced by the active top-level ruleset and that pf is actually evaluating packets on `lo0`. An anchor that can be listed with `pfctl` may still be inactive for packet filtering. The procedure for safely activating an anchor should be tested before class, without disrupting existing system firewall rules.

### 10. Step 6 — Verify the firewall policy

We will now test whether the policy behaves as intended.

For HTTP requests, use:

```bash
curl --noproxy '*' --interface SRC http://DST:PORT
```

For TCP connection tests, use:

```bash
nc -s SRC -z -w 2 DST PORT
```

Replace `SRC`, `DST`, and `PORT` with the appropriate addresses and port numbers.

#### Expected results

| Source   | Destination | Port | Expected result |
| -------- | ----------- | ---- | --------------- |
| External | Web         | 8443 | ALLOW           |
| External | Web         | 2222 | DENY            |
| External | App         | 8080 | DENY            |
| Web      | App         | 8080 | ALLOW           |
| Web      | App         | 2222 | DENY            |
| Admin    | Web         | 2222 | ALLOW           |
| Admin    | App         | 2222 | ALLOW           |
| App      | Web         | 8443 | DENY            |

**Student activity:** For each row, predict whether the connection will succeed. Then run the appropriate command and record the result.

The observed outcomes should match the policy if the laboratory firewall rules are correctly activated.

#### Inspect firewall statistics

Run:

```bash
sudo pfctl -a lab1 -s rules -v
```

This displays the rules and their counters.

Counters help determine whether traffic has matched a particular rule.

Now inspect the firewall state table:

```bash
sudo pfctl -s state | grep 127.0.0
```

The state table contains information about tracked connections.

**Discussion questions:**

1. Why should an external client access the web server but not the application server?
2. Why can the web server connect to the application server?
3. What is the advantage of `keep state`?
4. What information do rule counters provide?
5. What would happen if the final blocking rule were removed?

### 11. Optional exercise — Change the security policy

Suppose the organization introduces a new requirement:

**External clients must be allowed to access the internal application server directly.**

Ask students to identify the necessary firewall rule.

They should consider:

- Source and destination addresses.
- Destination port.
- The position of the new rule.
- The implications for network security.

After modifying the policy, students should test it again.

**Discussion:** Does providing additional connectivity also increase the potential attack surface?

### 12. Cleanup

Remove the laboratory rules from the dedicated anchor:

```bash
sudo pfctl -a lab1 -F all
```

If pf was previously disabled and you enabled it using `pfctl -E`, release the enable reference using its recorded token:

```bash
sudo pfctl -X <token>
```

Replace `<token>` with the actual token returned earlier.

Do not disable a firewall that was already enabled before the lesson.

Stop the Python server with `Ctrl-C`.

Remove loopback aliases if they are no longer needed:

```bash
sudo ifconfig lo0 -alias 127.0.0.2
sudo ifconfig lo0 -alias 127.0.0.3
sudo ifconfig lo0 -alias 127.0.0.4
sudo ifconfig lo0 -alias 127.0.0.5
```

### 13. Key takeaway

A firewall controls **which network communications are permitted**.

Network segmentation reduces unnecessary connectivity between services.

However, allowing a connection does not prove that the data received through it is authentic.

This introduces our next topic: checksums and digital signatures.

---

## Lesson 1B — Verifying Software Releases with Checksums and Digital Signatures

**Duration:** 50 minutes

### 1. Introduction: Can we trust a downloaded file?

Imagine downloading a software update from the Internet.

How can we determine whether:

- The file was modified during distribution?
- The file matches the version published by the developer?
- The file really comes from the expected publisher?

We will explore two mechanisms:

1. Cryptographic checksums.
2. Digital signatures.

### 2. Learning objectives

Students will learn to:

- Calculate a SHA-256 checksum.
- Recognize that even a small file modification changes its checksum.
- Explain why a checksum alone does not establish authenticity.
- Create a digital signature.
- Verify a signature using a public key.
- Understand the importance of obtaining public keys from trusted sources.

### 3. The scenario

The class will simulate three roles:

| Role      | Responsibility                       |
| --------- | ------------------------------------ |
| Publisher | Creates and signs a software release |
| Mirror    | Distributes the release file         |
| Verifier  | Downloads and verifies the release   |

A mirror is a server that distributes copies of software or other files.

The verifier already possesses the publisher's public key, `publisher.pub`, obtained through a trusted channel.

The laboratory uses simple text files instead of executable software.

This keeps the experiment safe and makes changes easy to understand.

### 4. Activity schedule

| Time        | Activity                                       |
| ----------- | ---------------------------------------------- |
| 65–72 min   | Explain publisher, mirror, verifier, and trust |
| 72–85 min   | Create checksums and modify a file             |
| 85–95 min   | Compare publisher and mirror checksums         |
| 95–105 min  | Create a digital signature                     |
| 105–115 min | Verify three different cases                   |

### 5. Step 1 — Create a software release

Create a temporary working directory:

```bash
lab1_dir=$(mktemp -d)
cd "$lab1_dir"
```

Create a small text file:

```bash
printf 'release=1.0\n' > release.txt
```

The file represents version 1.0 of a software release.

Calculate its SHA-256 checksum:

```bash
shasum -a 256 release.txt > publisher.sha256
```

The file `publisher.sha256` contains the reference checksum.

Verify the file:

```bash
shasum -a 256 -c publisher.sha256
```

**Expected result:**

```text
release.txt: OK
```

This confirms that the current content of `release.txt` matches the recorded checksum.

### 6. Step 2 — Modify the file

Create a second file containing a slightly different version:

```bash
printf 'release=1.1\n' > changed.txt
```

Compare the two checksums:

```bash
shasum -a 256 release.txt changed.txt
```

Although the difference is only one character, the two checksums will be different.

#### What does this demonstrate?

SHA-256 converts input data into a fixed-length digest.

Changing the input generally produces a completely different digest.

A cryptographic hash is useful for detecting modifications to files.

**Student question:** If a file changes by just one character, why is its checksum different?

### 7. Step 3 — Why is a checksum not enough?

Consider a potentially untrusted software mirror.

The mirror distributes a modified file and also publishes a checksum calculated from that modified file.

Simulate this situation:

```bash
shasum -a 256 changed.txt > mirror.sha256
shasum -a 256 -c mirror.sha256
```

**Expected result:**

```text
changed.txt: OK
```

The verification succeeds.

But does this prove that the file is authentic?

**No.**

It only proves that the file matches the checksum provided by the mirror.

If an attacker can change both the file and its checksum, the verification will still succeed.

A checksum does not independently establish who produced the file.

Now compare the modified release against the publisher's original checksum.

First, save a copy of the original file:

```bash
cp release.txt original.txt
```

Replace the release file with the modified version:

```bash
cp changed.txt release.txt
```

Verify using the original publisher checksum:

```bash
shasum -a 256 -c publisher.sha256
```

**Expected result:**

```text
release.txt: FAILED
```

The modification is detected because the reference checksum corresponds to the original file.

Restore the release:

```bash
cp original.txt release.txt
```

**Important concept:** A checksum is useful when the reference checksum is trusted. A checksum distributed next to the file by the same untrusted source does not independently prove the file's origin.

### 8. Step 4 — Introduce digital signatures

A digital signature provides a way to verify that data was signed using the private key associated with a particular public key.

The publisher uses a **private key** to sign the release.

The verifier uses the corresponding **public key** to check the signature.

The private key must remain secret.

The public key can be distributed, but its association with the intended publisher must be established through a trusted channel.

### 9. Step 5 — Generate the publisher's keys

Restrict permissions for new files:

```bash
umask 077
```

Generate an RSA private key:

```bash
openssl genrsa -out publisher.key 2048
```

Extract the corresponding public key:

```bash
openssl rsa -in publisher.key \
  -pubout -out publisher.pub
```

We now have:

| File            | Meaning                 |
| --------------- | ----------------------- |
| `publisher.key` | Publisher's private key |
| `publisher.pub` | Publisher's public key  |

The private key is used to sign files.

The public key is used to verify signatures.

For this exercise, the verifier is assumed to have obtained `publisher.pub` from the real publisher through a trusted method.

### 10. Step 6 — Sign the software release

Run:

```bash
openssl dgst -sha256 \
  -sign publisher.key \
  -out release.sig release.txt
```

The command creates a digital signature stored in `release.sig`.

The signature is calculated using SHA-256 and the publisher's RSA private key.

The verifier needs three items:

- The release file.
- The signature file.
- The trusted publisher public key.

### 11. Step 7 — Verify the digital signature

We will test three cases.

#### Case 1 — Original release

```bash
openssl dgst -sha256 \
  -verify publisher.pub \
  -signature release.sig release.txt
```

**Expected:** Verification succeeds.

The file matches the signed content.

#### Case 2 — Modified release

```bash
openssl dgst -sha256 \
  -verify publisher.pub \
  -signature release.sig changed.txt
```

**Expected:** Verification fails.

The file content no longer matches the signature.

#### Case 3 — Identical content under a different filename

Create a copy of the original release:

```bash
cp original.txt restored.txt
```

Verify the copy:

```bash
openssl dgst -sha256 \
  -verify publisher.pub \
  -signature release.sig restored.txt
```

**Expected:** Verification succeeds.

This demonstrates that the signature verification applies to the file's contents, not its filename.

### 12. Expected results summary

| Case | File             | Expected result | Explanation                                |
| ---- | ---------------- | --------------- | ------------------------------------------ |
| 1    | Original release | SUCCESS         | Content matches the signature              |
| 2    | Modified release | FAILURE         | Content has changed                        |
| 3    | Restored copy    | SUCCESS         | Content is identical to the signed release |

### 13. Discussion

Ask students:

1. What does a checksum prove?
2. Why can a modified file pass checksum verification?
3. What additional guarantee does a digital signature provide?
4. Why is the publisher's private key secret?
5. Why must the verifier trust the publisher's public key?
6. Can a valid signature guarantee that the software is free of vulnerabilities?

A valid digital signature establishes a relationship between the signed content and the private key associated with a trusted public key.

It does **not** guarantee that the software itself is safe or free of vulnerabilities.

### 14. Connecting Lessons 1A and 1B

The two exercises address different security problems.

| Firewall                                 | Digital signature                                         |
| ---------------------------------------- | --------------------------------------------------------- |
| Controls network reachability            | Verifies the authenticity and integrity of signed content |
| Restricts communications between systems | Helps detect unauthorized file modifications              |
| Uses network security policies           | Uses cryptographic mechanisms                             |

**Final concept:** Firewalls and digital signatures provide different, complementary protections. Neither replaces the other.

---

# Lesson 2 — Intrusion Detection and HTTPS Trust

**Duration:** 120 minutes

## Learning objectives

By the end of Lesson 2, students should be able to:

- Explain the difference between an IDS and an IPS.
- Understand how signature-based intrusion detection works.
- Identify false positives and false negatives.
- Tune detection rules using calibration data.
- Evaluate detection quality using precision, recall, and F1 score.
- Explain the relationship between TLS, certificates, and certificate authorities.
- Understand why certificate trust and hostname verification are both necessary.
- Explain how encryption affects network intrusion detection.

## Lesson schedule

| Time        | Activity                                               |
| ----------- | ------------------------------------------------------ |
| 0–5 min     | Introduction: detecting attacks and establishing trust |
| 5–55 min    | Part A — IDS with Suricata                             |
| 55–65 min   | Break                                                  |
| 65–115 min  | Part B — HTTPS and TLS trust                           |
| 115–120 min | Exit ticket and conclusions                            |

---

## Lesson 2A — Intrusion Detection with Suricata

**Duration:** 50 minutes

### 1. Introduction: What is intrusion detection?

A firewall controls which network connections are allowed.

However, some malicious activity may occur through connections that the firewall permits.

For example, an attacker might send a suspicious HTTP request to a publicly accessible web server.

An Intrusion Detection System (IDS) analyzes network activity and identifies patterns that may indicate malicious behavior.

An IDS generates alerts when suspicious traffic is detected.

An Intrusion Prevention System (IPS) can additionally take action to block traffic.

| IDS                      | IPS                                       |
| ------------------------ | ----------------------------------------- |
| Monitors network traffic | Monitors and can block traffic            |
| Generates alerts         | Generates alerts and may prevent activity |
| Often operates passively | Can operate inline                        |

In this exercise, we will use **Suricata as an offline IDS**.

We will analyze previously captured traffic stored in PCAP files.

There is no live network monitoring and no inline intrusion prevention.

### 2. Learning objectives

Students will learn how to:

- Run Suricata on a PCAP file.
- Apply a signature-based detection rule.
- Read generated alerts.
- Identify false positives.
- Improve a detection rule.
- Evaluate the improved rule using a separate test dataset.

### 3. Required laboratory files

The exercise uses datasets and utilities already available in the course repository.

| File or directory                    | Purpose                      |
| ------------------------------------ | ---------------------------- |
| `datasets/pcap/ids-calibration.pcap` | Calibration traffic          |
| `datasets/pcap/ids-test.pcap`        | Independent test traffic     |
| `datasets/labels/`                   | Reference traffic labels     |
| `tools/ids_metrics.py`               | Calculates detection metrics |
| `labs/lab04-intrusion-detection/`    | Contains Suricata rules      |

The commands below assume the repository has `v1` and `v2` as sibling directories and that Terminal is opened in `v2`.
The datasets and scripts are referenced using `../v1/`.

### 4. Activity schedule

| Time      | Activity                                    |
| --------- | ------------------------------------------- |
| 5–13 min  | IDS vs IPS, signatures, and false positives |
| 13–28 min | Run the baseline detection rule             |
| 28–40 min | Inspect false positives and tune the rule   |
| 40–52 min | Evaluate using the held-out test dataset    |
| 52–55 min | Discuss results and limitations             |

### 5. Step 1 — Prepare Suricata

If Suricata and jq are not installed:

```bash
brew install suricata jq
```

Locate the configuration file:

```bash
CFG="$(brew --prefix)/etc/suricata/suricata.yaml"
```

Create a directory for the baseline results:

```bash
mkdir -p ../v1/work/cal-base
```

### 6. Step 2 — Validate the baseline rule

Before analyzing packets, verify that the rule and Suricata configuration are valid:

```bash
suricata -T -c "$CFG" -S ../v1/labs/lab04-intrusion-detection/baseline.rules
```

`-T` option checks the configuration and reports errors.
`-S` option specifies the rule file.

### 7. Step 3 — Run Suricata on the calibration dataset

Execute:

```bash
suricata -c "$CFG" \
  -S ../v1/labs/lab04-intrusion-detection/baseline.rules \
  -r ../v1/datasets/pcap/ids-calibration.pcap \
  -l ../v1/work/cal-base
```

This command:

1. Loads the Suricata configuration.
2. Applies the baseline detection rule.
3. Reads the calibration PCAP file.
4. Writes the results to the output directory.

`-r` option selects the PCAP file.
`-l` option selects the output directory.

Suricata writes structured events to a JSON log, typically named `eve.json`.

### 8. Step 4 — Inspect generated alerts

Use jq to display the alert events:

```bash
jq 'select(.event_type=="alert") |
    {timestamp,src_ip,src_port,dest_ip,alert}' \
  ../v1/work/cal-base/eve.json
```

This extracts the relevant fields from the JSON output.

| Field       | Meaning                                        |
| ----------- | ---------------------------------------------- |
| `timestamp` | When the event occurred                        |
| `src_ip`    | Source IP address                              |
| `src_port`  | Source port                                    |
| `dest_ip`   | Destination IP address                         |
| `alert`     | Information about the triggered detection rule |

**Student task:** Identify the source, destination, and rule responsible for one alert.

### 9. Step 5 — Examine traffic in Wireshark

Open the calibration PCAP in Wireshark.

Use this display filter:

```text
http.request.uri contains "lab4-test-marker"
```

The filter identifies HTTP requests whose URI contains the marker `lab4-test-marker`.

Choose one Suricata alert and inspect the corresponding network flow in Wireshark.

Try to understand:

- Which packet triggered the alert?
- What was the request URI?
- Did the request really represent the event that the rule was intended to detect?
- Could a benign request produce a similar pattern?

Some packets may look suspicious to a broad detection rule even though they are not malicious.

These cases are called **false positives**.

### 10. Step 6 — Improve the detection rule

A broad rule can generate too many alerts.

We want the new rule to detect only requests containing the exact synthetic marker in the expected position.

Use the following tuned rule:

```text
alert http any any -> 10.0.20.10 any (msg:"lab4 synthetic marker tuned"; flow:established,to_server; http.uri; content:"/lab4-test-marker"; startswith; endswith; sid:1000001; rev:2;)
```

Save it as `tuned.rules` in:

```text
../v1/labs/lab04-intrusion-detection/
```

#### Understanding the important fields

| Element                       | Meaning                                                      |
| ----------------------------- | ------------------------------------------------------------ |
| `alert http`                  | Generate an alert for matching HTTP traffic                  |
| `any any`                     | Accept any source address and port                           |
| `10.0.20.10 any`              | Match traffic directed to the selected destination           |
| `flow:established,to_server`  | Require an established connection directed toward the server |
| `http.uri`                    | Inspect the HTTP request URI                                 |
| `content:"/lab2-test-marker"` | Search for the marker                                        |
| `startswith`                  | Require the match at the beginning of the inspected URI      |
| `endswith`                    | Require the match at the end                                 |
| `sid:1000001`                 | Signature identifier                                         |
| `rev:2`                       | Updated rule revision                                        |

The combination of `startswith` and `endswith` makes the URI match more restrictive.

Students should compare the tuned rule with the baseline rule.

**Question:** Why might a more specific detection rule generate fewer false positives?

### 11. Step 7 — Run the tuned rule on calibration data

Create a new output directory:

```bash
mkdir -p ../v1/work/cal-tuned
```

Run Suricata again:

```bash
suricata -c "$CFG" \
  -S ../v1/labs/lab04-intrusion-detection/tuned.rules \
  -r ../v1/datasets/pcap/ids-calibration.pcap \
  -l ../v1/work/cal-tuned
```

Inspect the alerts:

```bash
jq 'select(.event_type=="alert")' \
  ../v1/work/cal-tuned/eve.json
```

Compare the number and nature of alerts produced by the baseline and tuned rules.

**Expected observation:** The more specific rule should eliminate the benign look-alike detections present in the calibration dataset.

However, reducing false positives does not automatically mean that the rule is better in every situation.

It might also miss relevant traffic.

This is why we need an independent evaluation.

### 12. Step 8 — Evaluate on a separate test dataset

We now evaluate both versions using the held-out test PCAP.

The test dataset must not have been used to design the tuned rule.

Otherwise, the results could be biased.

Run:

```bash
for r in baseline tuned; do
  mkdir -p ../v1/work/test-$r

  suricata -c "$CFG" \
    -S ../v1/labs/lab04-intrusion-detection/$r.rules \
    -r ../v1/datasets/pcap/ids-test.pcap \
    -l ../v1/work/test-$r

  python3 ../v1/tools/ids_metrics.py \
    --labels ../v1/datasets/labels/ids-test.csv \
    --eve ../v1/work/test-$r/eve.json \
    --sid 1000001
done
```

The script executes the baseline and tuned rules on the same independent dataset.

It then calculates detection performance using the reference labels.

### 13. Understanding the evaluation metrics

Detection performance can be described using four outcomes.

| Metric              | Meaning                                       |
| ------------------- | --------------------------------------------- |
| True Positive (TP)  | A relevant event was correctly detected       |
| True Negative (TN)  | A benign event was correctly ignored          |
| False Positive (FP) | Benign traffic incorrectly generated an alert |
| False Negative (FN) | A relevant event was not detected             |

From these values, we calculate additional metrics.

**Precision** measures how many positive detections were correct.

\[
\text{Precision}=\frac{TP}{TP+FP}
\]

**Recall** measures how many relevant events were successfully detected.

\[
\text{Recall}=\frac{TP}{TP+FN}
\]

**F1 score** combines precision and recall.

\[
F_1=2\cdot
\frac{\text{Precision}\cdot\text{Recall}}
{\text{Precision}+\text{Recall}}
\]

Higher precision means fewer incorrect alerts among the reported positives.

Higher recall means fewer relevant events are missed.

The F1 score provides a single measure balancing the two.

### 14. Student comparison activity

Record the results in the following table.

| Metric    | Baseline rule | Tuned rule |
| --------- | ------------- | ---------- |
| TP        |               |            |
| TN        |               |            |
| FP        |               |            |
| FN        |               |            |
| Precision |               |            |
| Recall    |               |            |
| F1 score  |               |            |

**Discussion questions:**

1. Did tuning reduce false positives?
2. Did tuning also change the number of false negatives?
3. Which rule has better precision?
4. Which rule has better recall?
5. Is the rule with the highest precision always preferable?
6. Why should the test dataset be kept separate from calibration data?

### 15. Important limitations

There are several points students should understand.

**Data leakage:** A detection rule should not be repeatedly tuned using the final test dataset. Doing so makes the evaluation less reliable.

**Class imbalance:** In real traffic, benign events may be much more common than malicious events. A system can appear accurate simply because it classifies most traffic as benign.

**Synthetic traffic:** The laboratory marker is intentionally simple. Successfully detecting it does not demonstrate that the IDS can detect real cyberattacks.

**Encrypted traffic:** When HTTP is protected by HTTPS, a passive network sensor normally cannot inspect the HTTP request URI without access to decrypted traffic.

**Sensor placement:** The location of the sensor determines which network communications it can observe.

### 16. Alternative activity without Suricata

If Suricata is not available, students can inspect the same PCAP files using Wireshark or tshark.

They can:

1. Filter traffic using the HTTP URI marker.
2. Count matching network flows.
3. Compare the observed flows with the provided labels.
4. Manually calculate detection metrics.

This alternative preserves the central lesson: detection accuracy depends on the quality of the rule and the way it is evaluated.

### 17. Key takeaway

An IDS does not simply identify traffic as good or bad.

It applies detection logic that can produce correct alerts, false alarms, or missed detections.

Rule tuning must balance precision and recall, and the final evaluation should use independent data.

But what happens when traffic is encrypted?

This leads to our next activity.

---

## Lesson 2B — Should a Host Trust This HTTPS Server?

**Duration:** 50 minutes

### 1. Introduction: How does HTTPS establish trust?

When a browser connects to an HTTPS website, it must determine whether the server is presenting a certificate that can be trusted for the requested hostname.

This involves several concepts:

- TLS encryption.
- Digital certificates.
- Certificate authorities.
- Certificate chains.
- Trusted root certificates.
- Hostname verification.

A secure connection requires more than encryption.

The client must also verify the identity represented by the certificate.

### 2. Learning objectives

Students will learn to:

- Inspect a digital certificate.
- Identify the certificate issuer.
- Understand the role of a Certificate Authority (CA).
- Verify a server certificate against a trusted CA.
- Understand Subject Alternative Names (SANs).
- Explain why a certificate valid for a hostname may not be valid for an IP address.

### 3. Laboratory scenario

We will run a local HTTPS server at:

```text
127.0.0.1:8443
```

The server will use a certificate containing:

```text
DNS:localhost
```

This value appears in the certificate's Subject Alternative Name extension.

The certificate is issued by a small classroom Certificate Authority.

The classroom CA will **not** be installed in the operating system's trust store.

Instead, we will explicitly provide the CA certificate to curl using:

```bash
--cacert ca.crt
```

This allows us to test different trust decisions without modifying the macOS Keychain.

### 4. Activity schedule

| Time        | Activity                                       |
| ----------- | ---------------------------------------------- |
| 65–73 min   | Explain TLS, CA, trust anchors, and hostnames  |
| 73–85 min   | Inspect the server certificate                 |
| 85–93 min   | Test using the default trust store             |
| 93–103 min  | Test using the classroom CA                    |
| 103–112 min | Test using an IP address instead of a hostname |
| 112–115 min | Compare the three results                      |

### 5. Step 1 — Create the certificates

**Instructor preparation:** Generate the certificates before the lesson and keep the working directory available.

Create a temporary directory:

```bash
lab2_dir=$(mktemp -d)
cd "$lab2_dir"
umask 077
```

Create the CA configuration file:

```bash
cat > ca.cnf <<'CONFIG'
[req]
distinguished_name = dn
prompt = no
x509_extensions = ca_ext

[dn]
CN = 108931 Classroom CA

[ca_ext]
basicConstraints = critical,CA:TRUE,pathlen:0
keyUsage = critical,keyCertSign,cRLSign
subjectKeyIdentifier = hash
CONFIG
```

Create the server certificate extension file:

```bash
cat > server.ext <<'CONFIG'
basicConstraints = critical,CA:FALSE
keyUsage = critical,digitalSignature,keyEncipherment
extendedKeyUsage = serverAuth
subjectAltName = DNS:localhost
subjectKeyIdentifier = hash
authorityKeyIdentifier = keyid,issuer
CONFIG
```

These configurations define the role and properties of the certificates.

The CA certificate is allowed to sign certificates.

The server certificate is intended for server authentication and contains the DNS name `localhost`.

### 6. Step 2 — Generate the classroom CA

Run:

```bash
openssl req -new -x509 \
  -newkey rsa:2048 \
  -nodes -sha256 -days 7 \
  -config ca.cnf \
  -keyout ca.key \
  -out ca.crt
```

This creates:

| File     | Purpose                                   |
| -------- | ----------------------------------------- |
| `ca.key` | Private key belonging to the classroom CA |
| `ca.crt` | Classroom CA certificate                  |

The certificate is valid for seven days.

The CA's private key must remain protected.

### 7. Step 3 — Generate the server certificate

First, create a server private key and Certificate Signing Request (CSR):

```bash
openssl req -new \
  -newkey rsa:2048 \
  -nodes -sha256 \
  -subj '/CN=localhost' \
  -keyout server.key \
  -out server.csr
```

Now sign the CSR using the classroom CA:

```bash
openssl x509 -req \
  -in server.csr \
  -CA ca.crt \
  -CAkey ca.key \
  -CAcreateserial \
  -sha256 -days 7 \
  -extfile server.ext \
  -out server.crt
```

We now have a server certificate issued by the classroom CA.

### 8. Step 4 — Inspect the certificate

Run:

```bash
openssl x509 -in server.crt -noout \
  -subject -issuer
```

This displays:

- **Subject:** The identity represented by the certificate.
- **Issuer:** The entity that issued the certificate.

Now inspect the Subject Alternative Name:

```bash
openssl x509 -in server.crt -noout -text \
  | sed -n '/Subject Alternative Name/,+1p'
```

The relevant field should include:

```text
DNS:localhost
```

Finally, display the working directory:

```bash
pwd
```

**Student questions:**

1. Who issued the server certificate?
2. Which hostname is included in the certificate?
3. Does the certificate include the IP address `127.0.0.1` as a valid identity?
4. Why is the certificate's issuer important?

### 9. Step 5 — Start the HTTPS server

Open a Terminal tab in the certificate directory.

Run:

```bash
python3 - <<'PY'
from http.server import BaseHTTPRequestHandler, HTTPServer
import ssl

class LabHandler(BaseHTTPRequestHandler):
    def do_GET(self):
        body = b"108931 HTTPS lab\n"

        self.send_response(200)
        self.send_header("Content-Type", "text/plain")
        self.send_header(
            "Content-Length", str(len(body))
        )
        self.end_headers()
        self.wfile.write(body)

with HTTPServer(
    ("127.0.0.1", 8443), LabHandler
) as server:

    context = ssl.SSLContext(
        ssl.PROTOCOL_TLS_SERVER
    )

    context.load_cert_chain(
        "server.crt", "server.key"
    )

    server.socket = context.wrap_socket(
        server.socket,
        server_side=True
    )

    print(
        "Serving HTTPS on 127.0.0.1:8443",
        flush=True
    )

    server.serve_forever()
PY
```

The server listens on the local interface at port 8443.

It uses the server certificate and private key generated earlier.

Leave this Terminal tab open.

Open a second Terminal tab in the same folder to perform the client tests.

### 10. Step 6 — Test 1: Default certificate trust

First, connect without explicitly trusting the classroom CA.

```bash
curl -q -fsS --noproxy '*' \
  --max-time 5 \
  --resolve localhost:8443:127.0.0.1 \
  https://localhost:8443/
```

**Expected result:** The connection fails with a certificate trust error.

#### Why?

The server presents a certificate issued by the classroom CA.

However, the classroom CA is not in the client's default trusted CA store.

Therefore, the client cannot establish a trusted certificate chain.

The certificate may be cryptographically valid, but the client has no trusted basis for accepting its issuer.

**Question:** Does the fact that a server supports HTTPS automatically mean that its certificate can be trusted?

No. HTTPS uses TLS, but certificate validation must also succeed.

### 11. Step 7 — Test 2: Explicitly trust the classroom CA

Now provide the classroom CA certificate using `--cacert`.

Run:

```bash
curl -q -fsS --noproxy '*' \
  --max-time 5 \
  --cacert ca.crt \
  --resolve localhost:8443:127.0.0.1 \
  -w '\nHTTP %{http_code}\n' \
  https://localhost:8443/
```

**Expected result:**

```text
108931 HTTPS lab

HTTP 200
```

#### Why does this work?

The client now has the CA certificate needed to validate the server's certificate chain.

The requested hostname is `localhost`.

The server certificate includes:

```text
DNS:localhost
```

Therefore:

1. The certificate chain can be validated using the supplied classroom CA.
2. The hostname matches the certificate.
3. The TLS connection can be established.

The HTTP server then returns a successful response.

**Important:** In this example, the classroom CA is supplied only for this curl request. It is not added to the system-wide trust store.

### 12. Step 8 — Test 3: Connect using the IP address

Now use the same classroom CA, but change the URL from `localhost` to `127.0.0.1`.

Run:

```bash
curl -q -fsS --noproxy '*' \
  --max-time 5 \
  --cacert ca.crt \
  https://127.0.0.1:8443/
```

**Expected result:** The connection fails because the certificate does not contain a matching IP address in its Subject Alternative Name extension.

#### Why?

The certificate includes:

```text
DNS:localhost
```

It does not include:

```text
IP:127.0.0.1
```

The client must verify that the server certificate is valid for the identity used in the URL.

Trusting the issuer is not enough if the requested identity does not match.

This illustrates a fundamental principle of TLS:

**Certificate chain validation and hostname verification are separate requirements. Both must succeed.**

### 13. Step 9 — Compare the results

Complete the following table.

| Test | Requested host | Trust source     | Expected result |
| ---- | -------------- | ---------------- | --------------- |
| 1    | `localhost`    | Default CA store | FAILURE         |
| 2    | `localhost`    | Classroom CA     | SUCCESS         |
| 3    | `127.0.0.1`    | Classroom CA     | FAILURE         |

#### Explanation

**Test 1:** The hostname matches, but the issuer is not trusted.

**Test 2:** The issuer is trusted and the hostname matches.

**Test 3:** The issuer is trusted, but the requested IP address is not included in the certificate SAN.

These experiments demonstrate that a client needs both a trustworthy certificate chain and a valid identity match.

### 14. What does a successful TLS connection establish?

When certificate validation succeeds and the TLS handshake completes, the client establishes an encrypted connection with a server that has demonstrated possession of the private key corresponding to a certificate valid for the requested identity.

However, HTTPS does not automatically guarantee that:

- The server's application is free of vulnerabilities.
- The website is harmless.
- The information provided by the application is correct.
- The server cannot behave maliciously.
- The user is protected from every kind of cyberattack.

TLS provides important communication security properties, but it does not replace application security.

### 15. Practical notes and troubleshooting

The exact certificate error message may vary depending on the TLS library used by curl.

Before class, test all three requests and save their expected outputs.

If port 8443 is already used by another process, choose a different port and update it consistently in:

- The Python HTTPS server.
- All curl commands.
- The `--resolve` argument.

To stop the server, press:

```text
Ctrl-C
```

### 16. Connecting Lessons 2A and 2B

Recall that Suricata inspected HTTP traffic and looked for a specific request URI.

With HTTPS, the HTTP request is encrypted inside the TLS connection.

A passive sensor generally cannot read the request URI unless the traffic is decrypted at an authorized inspection point or the sensor receives access to suitable decrypted data.

This creates a security trade-off.

Encryption improves confidentiality, but it reduces the amount of application-level information visible to passive monitoring systems.

Network detection and encrypted communication therefore need to be designed together.

**Final concept:** An intrusion detection system and TLS solve different problems. An IDS looks for suspicious behavior, while TLS protects communications and helps authenticate the server.

---

# Final Review — Connecting the Four Modules

The two lessons demonstrate four complementary cybersecurity mechanisms.

| Mechanism         | Main purpose                                                  | What it does not guarantee                   |
| ----------------- | ------------------------------------------------------------- | -------------------------------------------- |
| Firewall          | Restricts network communications                              | That allowed traffic is harmless             |
| Digital signature | Verifies signed content and its relationship to a trusted key | That the signed software is secure           |
| IDS               | Identifies traffic matching suspicious patterns               | That every attack will be detected           |
| TLS/PKI           | Protects communication and validates server identity          | That the server's application is trustworthy |

## Final questions for students

1. Why is a default-deny firewall policy generally safer than allowing every connection?
2. What is the difference between a checksum and a digital signature?
3. Why is a trusted public key necessary when verifying a digital signature?
4. What is the difference between an IDS and an IPS?
5. Why are false positives and false negatives important when evaluating detection systems?
6. Why should IDS rules be evaluated on data separate from the calibration data?
7. Why can an HTTPS connection fail even when the certificate is signed by a trusted CA?
8. How does TLS encryption affect a passive intrusion detection system?

## Instructor assessment: Exit tickets

At the end of Lesson 1, ask students to explain one permitted and one denied network connection, followed by the difference between checksum verification and digital signature verification.

At the end of Lesson 2, ask students to compare precision and recall, complete the three-row HTTPS trust matrix, and explain what a successful TLS handshake establishes—and what it does not establish.

## Main takeaway

Effective cybersecurity requires multiple mechanisms working together.

- **Firewalls** determine which communications are allowed.
- **Checksums and digital signatures** help verify data integrity and authenticity.
- **Intrusion Detection Systems** monitor activity for suspicious patterns.
- **TLS and PKI** provide encrypted communication and certificate-based identity verification.

No individual mechanism can provide complete security.

The central lesson is that cybersecurity depends on combining complementary protections, understanding their limitations, and verifying that each protection behaves as intended.
