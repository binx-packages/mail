# mail

Sending email from [BinX](https://github.com/binx-lang/compiler), written in BinX: SMTP, Amazon SES, Mailgun, Postmark, Resend and SendGrid, with messages built once and sent by any of them.

```sh
binx add github.com/binx-packages/mail
```

```
import mail

fn main() -> ! {
  let mailer = mail.smtp(mail.smtp_server("smtp.bixi.example", 587).login("lea", "montreal-2026"))

  let m = mail.message()
    .from("Bixi Montréal <recus@bixi.example>")
    .to("Léa Tremblay <lea@example.com>")
    .subject("Votre reçu")
    .text("Merci, Léa!")
    .html("<p>Merci, <b>Léa</b>!</p>")
    .attach_file("receipts/1043.pdf")?

  let sent = mailer.send(m)?
  print("sent: {sent.message_id}")
}
```

What it does, in short:

- **Messages** with a text part, an HTML part, attachments and images inside the HTML, written as correct MIME (`multipart/mixed`, `alternative` and `related`, base64 and quoted-printable, lines within the limits, names and subjects in any language encoded as RFC 2047 says). To, Cc, Bcc, Reply-To, Sender, Return-Path, your own headers, priority, tags and metadata. A Message-ID and a Date on every message.
- **A template written once** in Markdown for both the HTML part and the text part, as Laravel's Markdown mail.
- **Addresses checked** as RFC 5322 reads them (display names, quotes, comments, lists), with internationalized domains (`bücher.example` goes as `xn--bcher-kva.example`) and UTF-8 mailboxes over SMTPUTF8.
- **SMTP** with STARTTLS or TLS from the start, certificates always checked, PLAIN, LOGIN and XOAUTH2 logins (Gmail, Microsoft 365), and a **pool** of connections reused by every process of the program.
- **Amazon SES** (its v2 API, signed with the [aws](https://github.com/binx-packages/aws) package), **Mailgun**, **Postmark**, **Resend** and **SendGrid** through their HTTP APIs, each with its documented errors turned into failures with a kind.
- **log** and **array** mailers for development and tests, **failover** and **round robin** across several mailers.
- **DKIM** signatures with RSA-SHA256 and Ed25519-SHA256 (RFC 8463), alone or both, checked in the tests by a second implementation, against RFC 8463's own signatures (the RSA one made again byte for byte), and by Python's dkimpy.
- **`mail.fake()`** with `assert_sent`, `assert_not_sent` and `assert_queued`, as Laravel's `Mail::fake()`.
- **Sending later** through the [queue](https://github.com/binx-packages/queue) package.
- **Secrets hidden**: passwords, tokens, API keys and DKIM keys are `#[Sensitive]`, so logs and JSON show `[hidden]`, and no failure includes them.
- Tested against a real SMTP server (**Mailpit**, three ways) and pretend servers and APIs for everything a real one rarely does, with every line of the package run by the tests.

An example that uses most of it: [examples/receipts.bx](examples/receipts.bx).

## Contents

- [Messages](#messages)
- [Addresses](#addresses)
- [Templates](#templates)
- [Mailers](#mailers)
- [SMTP](#smtp)
- [Amazon SES](#amazon-ses)
- [Mailgun, Postmark, Resend and SendGrid](#mailgun-postmark-resend-and-sendgrid)
- [sendmail](#sendmail)
- [Log and array](#log-and-array)
- [Failover and round robin](#failover-and-round-robin)
- [From the environment](#from-the-environment)
- [DKIM](#dkim)
- [Testing with fake](#testing-with-fake)
- [Sending later: the queue](#sending-later-the-queue)
- [Failures](#failures)
- [Compared with Laravel mail, go-mail and lettre](#compared-with-laravel-mail-go-mail-and-lettre)
- [Tests](#tests)
- [License](#license)

## Messages

`mail.message()` starts an empty message; each method gives a changed copy, so one message can be the start of many.

```
let base = mail.message()
  .from("Bixi Montréal <recus@bixi.example>")
  .reply_to("Service Bixi <aide@bixi.example>")

let m = base
  .to("Léa Tremblay <lea@example.com>, marc@example.com")
  .cc("Zoé Côté <zoe@example.com>")
  .bcc("audit@bixi.example")
  .subject("Votre reçu pour la commande 1043")
  .text("Merci!")
  .html("<p>Merci!</p><img src=\"cid:logo\">")
  .embed_file("logo", "assets/logo.png")?
  .attach("reçu.pdf", pdf, "application/pdf")
  .header("List-Unsubscribe", "<https://bixi.example/u/1043>")
  .tag("receipt")
  .metadata("order", "1043")
  .priority(1)
```

| Method | What it does |
|---|---|
| `from(address)` | The author. Required (or the mailer's default, `with_from`). |
| `sender(address)` | Who sent it on the author's behalf (the `Sender` header). |
| `return_path(address)` | Where bounces go: the SMTP envelope's sender (`MAIL FROM`), SES's feedback address. |
| `to(addresses)`, `cc(addresses)`, `bcc(addresses)` | Recipients; each call adds, and takes one address or a list separated by commas. Bcc never shows in the message. |
| `reply_to(addresses)` | Where replies go. |
| `subject(text)` | The subject, in any language. |
| `text(body)`, `html(body)` | The text part and the HTML part; with both, readers choose (`multipart/alternative`). |
| `markdown(source, values)`, `markdown_with(source, values, theme)` | Both parts from one template (see [Templates](#templates)). |
| `attach(name, data, content_type)` | A file from `Bytes`. |
| `attach_file(path)` | A file from the disk; its type is guessed from the name (`mail.type_of`). |
| `embed(id, data, content_type)`, `embed_file(id, path)` | An image shown inside the HTML as `<img src="cid:id">`. |
| `header(name, value)` | A header of your own. The ones the message writes itself (`From`, `Subject`, `Content-Type`...) are refused: use their method. |
| `tag(name)`, `metadata(key, value)` | For the provider's statistics and webhooks (Mailgun's `o:tag` and `v:`, Postmark's `Tag` and `Metadata`, Resend's and SES's tags, SendGrid's categories and custom args). Over SMTP and in the log they go as `X-Tags` and `X-Metadata-key`. |
| `priority(level)` | 1 (highest) to 5 (lowest): `X-Priority` and `Importance`. |
| `message_id(id)` | Your own Message-ID (`1043@bixi.example`, without `<>`); otherwise one is made from 16 random bytes and the From domain. |
| `date(t)` | Your own Date; otherwise the moment it's sent. |

And to read one back (in tests, mostly):

| Method | Gives |
|---|---|
| `recipients()` | Every address of To, Cc and Bcc (just the addresses, domains in their ASCII form). |
| `sent_to(email)` | Whether it goes to that address, in any case. |
| `has_attachment(name)` | Whether a file of that name goes with it. |
| `check()` | Fails with `Invalid` listing every problem, field by field (`e.fields`): what `send` does first. |

`mail.type_of("plan.pdf")` gives `application/pdf` (PDF, images, text, CSV, HTML, calendar, JSON, XML, ZIP and Office files; `application/octet-stream` for anything else).

Every mailer gives back a `Sent`: `mailer` (its name), `message_id`, `id` (the provider's id, or the SMTP server's answer), and `recipients`.

How the message is written, so every reader shows it the same way:

- Text parts go as they are (7bit) when they're ASCII with short lines, else as quoted-printable; files as base64, in lines of 76.
- Headers are folded at spaces to stay under 78 characters; text in other languages goes as RFC 2047 encoded words that never split a character; file names as RFC 2231 (`filename*=utf-8''re%C3%A7u.pdf`) and RFC 2047 both, for old and new readers.
- Line breaks become CRLF; a header value with a line break is refused (no header injection).

## Addresses

```
let a = mail.address("\"Gagnon, Marc\" <marc@québec.example>")?
a.name      // Gagnon, Marc
a.email     // marc@xn--qubec-csa.example
a.text()    // "Gagnon, Marc" <marc@xn--qubec-csa.example>
a.domain()  // xn--qubec-csa.example

let list = mail.addresses("lea@example.com, Zoé <zoe@example.com>")?
```

Read as RFC 5322 says: display names plain or quoted, comments `(like this)` left out, quoted local parts (`"lea tremblay"@example.com`), address literals (`lea@[192.0.2.1]`). Domains in other scripts become their ASCII form (IDNA punycode, with the full-width and ideographic dots of Chinese and Japanese keyboards read as dots); a UTF-8 mailbox (`zoé@exemple.ca`) is kept, and sent over SMTP only to servers announcing SMTPUTF8. Each refusal says why: `mail: "lea.example.com" has no @`, `mail: a part of the domain starts or ends with - in "lea@-bixi.example"`...

## Templates

One Markdown text gives the HTML part (a whole page with inline styles, which email readers need) and the text part (readable as plain text), as Laravel's Markdown mail:

```
let source = """
  # Merci, :name!

  Your ride from **:from** to **:to** took :minutes minutes.

  - Ride: :price
  - QST and GST included

  button: [See your rides](https://bixi.example/rides)

  > Questions? Answer this message.
  """

let m = mail.message().markdown(source, {"name": "Léa", "from": "Berri-UQAM", "to": "Atwater", "minutes": "14", "price": "3.25 $"})

// With a name on top, a footer, and a color for buttons and quotes:
let theme = mail.theme("Bixi Montréal", "Bixi, 1 rue Sainte-Catherine, Montréal", "#d52b1e")
let themed = mail.message().markdown_with(source, values, theme)

// Or just the two texts:
let r = mail.render_with(source, values, theme)   // r.html, r.text
```

- `:key` is replaced by its value (longest names first, so `:city_name` isn't `:city` + `_name`). Values are escaped in the HTML, so `<script>` in a name stays text.
- `#`, `##`, `###` headings; paragraphs; `-`, `*` and `1.` lists; `> ` a panel; `---` a rule; `button: [label](url)` a button; `**bold**`, `*italic*` or `_italic_`, `` `code` ``, `[links](url)` (as `label (url)` in the text part).
- Links to `javascript:`, `data:` and `vbscript:` become `#`.

## Mailers

A `Mailer` sends messages: `mailer.send(m)?`. It's a value: keep one for the program and use it from any process; the SMTP pool behind it is shared.

| Method | What it does |
|---|---|
| `send(m)` | Checks the message and sends it: gives a `Sent`, or fails (see [Failures](#failures)). |
| `with_from(address)` | A default From, for messages without one (Laravel's global "from"). |
| `signed(dkim)` | Signs every message with DKIM (see [DKIM](#dkim)). |
| `named(name)` | Its name in `Sent` and in the log. |
| `retry_after(ms)` | Failover and round robin: how long a mailer that failed is tried last (60 s by default). |
| `close()` | Closes the SMTP connections (with QUIT). Sending afterwards fails. |
| `sent()`, `clear()` | The array mailer's messages, and forgetting them. |

## SMTP

```
let s = mail.smtp_server("smtp.bixi.example", 587)   // STARTTLS required (port 465: TLS from the start)
  .login("lea", "montreal-2026")
  .timeout(10_000)

let mailer = mail.smtp(s)
```

`mail.smtp_server(host, port)` gives the defaults: STARTTLS required (TLS from the start on port 465), the server's certificate checked against the system's authorities, 30 seconds to answer, up to 4 connections open, closed after 60 seconds unused. Then:

| Setting | What it does |
|---|---|
| `login(user, password)` | PLAIN, LOGIN or CRAM-MD5, as the server offers (in that order). |
| `oauth(user, token)` | XOAUTH2 with an OAuth2 access token (Gmail, Microsoft 365). A refused token gives the server's reason. |
| `using_mechanism(name)` | `"PLAIN"`, `"LOGIN"`, `"CRAM-MD5"` or `"XOAUTH2"`, instead of choosing. CRAM-MD5 never sends the password, only a keyed hash of the server's challenge; over TLS, PLAIN is as safe and simpler. |
| `implicit_tls()` | TLS from the first byte ("SMTPS", port 465). |
| `starttls()` | STARTTLS, required: a server that doesn't offer it is refused. |
| `opportunistic_tls()` | STARTTLS when offered, else in the clear. |
| `without_tls()` | No TLS: for Mailpit or a relay on the same computer. |
| `trusting(ca_file)` | Trusts the authorities in this PEM file instead of the system's. |
| `hello(name)` | The name given in EHLO (this computer's name by default). |
| `timeout(ms)` | How long the server has to connect and to answer each command. |
| `pool(size)`, `idle_timeout(ms)`, `messages_per_connection(n)` | The pool: connections open at once, how long one unused stays open, and how many messages one carries before a fresh one (for servers that limit messages per session). |

What it takes care of:

- A password never goes in the clear over a network: without TLS it's only sent to `localhost`, `127.0.0.1` or `::1`.
- Lines a server sends ahead with its answer to STARTTLS are refused (the 2011 "STARTTLS command injection").
- EHLO, then HELO for old servers; EHLO again after STARTTLS; `SIZE` checked before sending and given on `MAIL FROM`; `SMTPUTF8` and `8BITMIME` when the addresses need them; dots at the start of lines doubled.
- The pool checks an idle connection with `RSET` before using it, and opens a new one if the server closed it. After a refusal the connection is reset and kept; after `421`, a timeout or a broken connection, it's closed. A process that dies while holding a connection doesn't keep it from the others.

Every SMTP failure says what the server answered and when: `e.fields` has `code`, `reply` and `stage` (`the sender ...`, `the recipient ...`, `DATA`, `the message`, `the login of ...`), and `recipient` for a refused recipient.

`mail.smtp_url(url)` reads the same settings from a URL, as Laravel's `MAIL_URL` and lettre's `from_url`:

```
mail.smtp_url("smtp://lea:montreal-2026@smtp.bixi.example:587")?       // STARTTLS
mail.smtp_url("smtps://apikey:SG.xxx@smtp.sendgrid.net")?               // TLS, port 465
mail.smtp_url("smtp://127.0.0.1:1025?tls=none")?                        // Mailpit
mail.smtp_url("smtp://lea%40bixi.example:pw@smtp.bixi.example?tls=opportunistic&hello=app.bixi.example&timeout=5000&pool=8&mechanism=login")?
```

## Amazon SES

```
import aws

let mailer = mail.ses(aws.session()?)                    // region and credentials as the AWS SDKs find them
let tracked = mail.ses_with(aws.session()?, "receipts")  // with a configuration set
```

SES's v2 `SendEmail` with the raw message (so attachments, inline images and DKIM signatures go as they are), every recipient in `Destination` (Bcc too), tags and metadata as `EmailTags`, the return path as `FeedbackForwardingEmailAddress`. Signed with Signature Version 4 by the aws package, and tried again with growing pauses when SES throttles or fails on its side (`session.with_attempts(n)`, 3 by default). `AWS_ENDPOINT_URL_SESV2` or `AWS_ENDPOINT_URL` send it elsewhere (LocalStack). SES's errors keep their name: `mail: ses: Email address is not verified... [MessageRejected]`, with `status`, `code` and `request_id` in `e.fields`.

## Mailgun, Postmark, Resend and SendGrid

```
let mg = mail.mailgun(mail.api("key-...").domain("mg.bixi.example"))   // .in_eu() for api.eu.mailgun.net
let pm = mail.postmark(mail.api("server-token").stream("outbound"))
let rs = mail.resend(mail.api("re_..."))
let sg = mail.sendgrid(mail.api("SG...."))                             // .in_eu() for api.eu.sendgrid.com
```

`mail.api(key)` holds the key (hidden from logs) and settings: `at(url)` (another address: a proxy, a test server), `domain(name)` (Mailgun's sending domain), `stream(name)` (Postmark's message stream), `in_eu()`, `timeout(ms)` (30 s by default).

| | What goes | Authentication | Gives as `Sent.id` |
|---|---|---|---|
| Mailgun | The whole message (`messages.mime`), every recipient as `to`, tags as `o:tag`, metadata as `v:` | Basic `api:key` | Mailgun's id |
| Postmark | The parts as JSON (Postmark signs), one `Tag` (more is refused, not lost), `Metadata`, the message stream | `X-Postmark-Server-Token` | `MessageID` |
| Resend | The parts as JSON, tags and metadata as tags, the Message-ID as `Idempotency-Key` | Bearer | `id` |
| SendGrid | One personalization with every recipient, the parts as JSON, tags as categories, metadata as custom args | Bearer | `X-Message-Id` |

Each provider's error answers become failures with a kind (see [Failures](#failures)), with the provider's own words: `mail: postmark: Invalid email request [ErrorCode 300]`, `mail: sendgrid: The from email does not contain a valid address. (from.email)`.

## sendmail

```
let mailer = mail.sendmail()                                   // /usr/sbin/sendmail
let work = mail.sendmail_command("/usr/bin/msmtp", ["--account=work"], 30_000)
```

Each message goes to the system's sendmail program (Postfix, Exim, msmtp and OpenSMTPD all install one) as Laravel's sendmail mailer does: `sendmail -i -f <sender> -- <recipients>`, with the message on its input. The recipients go as arguments, so Bcc never appears in the message, and `--` keeps an address from being read as an option. Each message has 60 seconds by default; `sendmail_command` takes another program, arguments of its own and a time limit in milliseconds.

The program's exit code (the standard `sysexits.h` codes) decides the failure: a wrong address or message (64, 65, 67, 68) is `Invalid`, a mail system that's down or busy (69, 71, 74, 75), too slow, or stopped by a signal is `Unavailable`, 77 is `Forbidden`, anything else is `Failed`. What sendmail printed on its error output is part of the message.

It starts another program, so an app using it needs the `programs` permission (`"permissions": {"mail": ["network", "files", "environment", "programs"]}`), and it can't run in a `"sandbox": true` program: use SMTP to the local server there.

## Log and array

```
let dev = mail.log()                       // each message on standard output, as it would travel
let file = mail.log_file("storage/mail.log")
let mine = mail.log_with(fn(entry: String) => observe.info(entry))

let memory = mail.array()                  // kept in memory
memory.send(m)?
memory.sent()[0].mime                      // the message as it would travel
memory.clear()
```

A log entry starts with `mail: log: message <id> to lea@example.com, marc@example.com`, then the whole message. The array mailer keeps an `Outgoing` per message: `mailer`, `message`, `mime`, `recipients`, `message_id`.

## Failover and round robin

```
// SES; Postmark when SES is down; the log if both are.
let mailer = mail.failover([mail.ses(session), mail.postmark(mail.api(token)), mail.log()])

// The work shared by two SMTP relays, each message starting with the next.
let shared = mail.round_robin([mail.smtp(relay_a), mail.smtp(relay_b)])
```

As Laravel's failover and roundrobin mailers. A mailer that fails is tried last for the next 60 seconds (`retry_after(ms)` changes it), so a server that's down doesn't slow every message. A message that's wrong (`Invalid`) isn't tried elsewhere: it would be refused there too. When all fail: `Unavailable`, `mail: every mailer failed: ...` with each reason.

## From the environment

`mail.from_env()` makes a mailer from Laravel's variables, so an app moving from Laravel keeps its `.env`:

| Variable | |
|---|---|
| `MAIL_MAILER` | `smtp` (the default), `ses`, `mailgun`, `postmark`, `resend`, `sendgrid`, `sendmail`, `log` or `array` |
| `MAIL_SENDMAIL_PATH` | The sendmail program and its arguments (`/usr/sbin/sendmail -bs -i` by default, as Laravel's); `-bs`, `-t` and `-i` are left out, since the recipients always go as arguments |
| `MAIL_URL` | An SMTP URL (see `smtp_url`); or `MAIL_HOST` (127.0.0.1), `MAIL_PORT` (2525), `MAIL_SCHEME` (`smtps` for TLS from the start; else STARTTLS, only when offered on this computer), `MAIL_USERNAME`, `MAIL_PASSWORD`, `MAIL_EHLO_DOMAIN` |
| `MAIL_FROM_ADDRESS`, `MAIL_FROM_NAME` | The default From |
| `MAILGUN_DOMAIN`, `MAILGUN_SECRET`, `MAILGUN_ENDPOINT` | Mailgun |
| `POSTMARK_TOKEN`, `POSTMARK_MESSAGE_STREAM_ID` | Postmark |
| `RESEND_KEY` | Resend |
| `SENDGRID_API_KEY` | SendGrid |
| `SES_CONFIGURATION_SET` and the AWS variables | SES |

A missing variable fails with `Invalid`: `mail: MAILGUN_SECRET is missing`.

## DKIM

```
let dkim = mail.dkim_key("bixi.example", "2026", env.get("DKIM_KEY") ?? "")?
let mailer = mail.smtp(s).signed(dkim)

dkim.dns_name()     // 2026._domainkey.bixi.example
dkim.dns_record()   // v=DKIM1; k=rsa; p=MIIBIjANBgkqhkiG9w0BAQEFAAOCAQ8AMIIBCgKCAQEA...
```

RSA-SHA256 or Ed25519-SHA256 signatures (RFC 6376, RFC 8463), relaxed/relaxed by default. Every receiver checks RSA; Ed25519 keys and signatures are much shorter, but not every receiver checks them yet. RFC 8463 suggests both, each under its own selector:

```
let rsa = mail.dkim_key("bixi.example", "2026r", env.get("DKIM_RSA_KEY") ?? "")?
let ed = mail.dkim_key("bixi.example", "2026e", env.get("DKIM_ED25519_KEY") ?? "")?
let mailer = mail.smtp(s).signed(rsa).signed(ed)     // two signatures on every message
```

`mail.dkim_key` reads RSA keys as OpenSSL writes them (`openssl genpkey -algorithm RSA -pkeyopt rsa_keygen_bits:2048`: "BEGIN PRIVATE KEY", or PKCS#1's "BEGIN RSA PRIVATE KEY"), Ed25519 keys as PEM (`openssl genpkey -algorithm ed25519`), as 32 bytes in base64 (the seed), or 64 (libsodium's seed and public key, checked to belong together). `mail.dkim_rsa(domain, selector, pem)` and `mail.dkim(domain, selector, seed)` take each kind directly; `kind()` says which. An RSA record is long: DNS servers take it as several quoted strings of up to 255 characters. Settings: `canonicalization("relaxed" or "simple", "relaxed" or "simple")`, `sign_headers([...])` (by default those of From, Sender, Reply-To, Subject, Date, To, Cc, Message-ID, In-Reply-To, References, MIME-Version, Content-Type, Content-Transfer-Encoding and the List- headers present, with From signed once more so a second one can't be added), `with_identity("@bixi.example")`, `expires_after(ms)`, `at(t)` (a fixed time, for tests).

Signed messages go over SMTP, SES, Mailgun, the log and the array mailer as they are. Postmark, Resend and SendGrid build the message from its parts and sign it themselves with your domain's key (set up in their dashboards).

The signatures are checked in the tests by a second implementation written there (its own canonicalization, `crypto.rsa_verify` and `crypto.ed25519_verify`), against both signatures of RFC 8463's own example (the package makes its RSA signature again, byte for byte), and were checked by Python's [dkimpy](https://launchpad.net/dkimpy) for every canonicalization, before and after going through Mailpit.

## Testing with fake

```
fn test_a_receipt_is_sent() -> ! {
  mail.fake()
  checkout(order)?
  mail.assert_sent(fn(m: mail.Message) => m.sent_to("lea@example.com") and m.has_attachment("reçu.pdf"))
  mail.assert_not_sent(fn(m: mail.Message) => m.sent_to("marc@example.com"))
  mail.assert_sent_count(1)
  mail.assert_nothing_queued()
}
```

After `mail.fake()`, every mailer in this process (and the processes it starts) keeps messages instead of sending them, and `mail.enqueue` keeps them as queued. Messages are still checked, so a wrong address fails the test. `assert_sent`, `assert_not_sent`, `assert_sent_count(n)`, `assert_nothing_sent`, `assert_queued`, `assert_not_queued` and `assert_nothing_queued` panic with what was sent instead; `mail.sent_messages()` and `mail.queued_messages()` give the messages; `mail.stop_faking()` goes back to sending.

## Sending later: the queue

Through the [queue](https://github.com/binx-packages/queue) package, on any of its stores (PostgreSQL, SQLite, Redis with [queue-redis](https://github.com/binx-packages/queue-redis), memory): the message goes into a job of kind `mail.send` (`mail.JOB`) as JSON, and a worker sends it.

```
let jobs = queue.on_postgres(env.get("DATABASE_URL") ?? "")?

// Where the message is made (a request): checked now, and given its Message-ID.
mail.enqueue(jobs, m)?
mail.enqueue_job(jobs, mail.job(m).delay(60_000).on_queue("mail"))?

// With your data, in one PostgreSQL transaction: a rollback takes the message away too.
db.transaction(fn(tx: postgres.Conn) -> ! {
  tx.exec("insert into orders (id) values ($1)", [1043])?
  mail.enqueue(queue.postgres(tx), m)?
})?

// The worker:
queue.worker(jobs).handle(mail.JOB, mail.handler(mailer)).run()?
```

`mail.job(m)` gives the job to change before pushing (`delay`, `on_queue`, `tries`...); `mail.from_job(j)` reads the message back; `mail.handler(mailer)` is the function a worker runs for each one. A message that fails to send fails its job, and the queue tries it again later with the same Message-ID, so receivers that already got it drop the copy.

## Failures

Every failure's message starts with `mail: ` and never includes a password, token or key. Its kind says what to do:

| Kind | When | What to do |
|---|---|---|
| `Invalid` | The message is wrong (an address, a header, too big, refused by the server or the API as such), or a setting is | Fix the message; trying again won't help |
| `Unauthorized` | The login, token or key is refused | Fix the credentials |
| `Forbidden` | The account can't send (SES suspended, a key without the right) | Fix the account |
| `NotFound`, `Conflict` | An API says so (a domain or configuration set that doesn't exist...) | Fix the settings |
| `Unavailable` | The server or the network is down or busy (4xx replies, 429, 5xx, timeouts); `e.fields["retry"]` is `"yes"` | Try again later (the queue does) |
| `Failed` | Anything else (a TLS handshake that fails, a server answering nonsense) | Look at the message |

`e.fields` adds the details: `code`, `reply` and `stage` for SMTP; `status`, `code` (and `request_id` for SES) for the APIs; the field names for a message that doesn't pass `check()`.

## Compared with Laravel mail, go-mail and lettre

| | mail | Laravel mail | go-mail | lettre |
|---|---|---|---|---|
| Text, HTML, attachments, inline images | ✅ | ✅ | ✅ | ✅ |
| RFC 2047 headers, quoted-printable, base64, line limits | ✅ | ✅ | ✅ | ✅ |
| To, Cc, Bcc, Reply-To, Sender, Return-Path, own headers | ✅ | ✅ | ✅ | ✅ |
| Message-ID and Date | ✅ | ✅ | ✅ | ✅ |
| Addresses parsed as RFC 5322 (display names, quotes, lists) | ✅ | ✅ | ✅ | ✅ |
| One template for the HTML and the text part | ✅ | ✅ | — | — |
| Tags and metadata for providers | ✅ | ✅ | — | — |
| SMTP with STARTTLS and TLS, certificates checked | ✅ | ✅ | ✅ | ✅ |
| PLAIN and LOGIN | ✅ | ✅ | ✅ | ✅ |
| XOAUTH2 | ✅ | ✅ | ✅ | ✅ |
| CRAM-MD5 | ✅ | ✅ | ✅ | — |
| A pool of SMTP connections | ✅ | — | — | ✅ |
| Amazon SES (API) | ✅ | ✅ | — | — |
| Mailgun, Postmark, Resend (API) | ✅ | ✅ | — | — |
| SendGrid (API) | ✅ | add-on | — | — |
| sendmail | ✅ | ✅ | ✅ | ✅ |
| Log or file | ✅ | ✅ | ✅ | ✅ |
| In memory (array) | ✅ | ✅ | — | ✅ |
| Failover and round robin | ✅ | ✅ | — | — |
| DKIM with Ed25519 | ✅ | — | add-on | ✅ |
| DKIM with RSA | ✅ | ✅ | add-on | ✅ |
| Passwords and keys hidden from logs | ✅ | ✅ | — | — |
| Fake mailer with assertions | ✅ | ✅ | — | — |
| Sending through a queue | ✅ | ✅ | — | — |

"add-on": through a separate package (Symfony's SendGrid bridge for Laravel, go-mail-middleware's DKIM for go-mail).

## Tests

```sh
./test.sh            # Mailpit and PostgreSQL in Docker, every test, coverage must be 100%, then the example
./test.sh --up       # leaves the servers running, to run one file: binx test smtp_test.bx
./test.sh --down     # removes them
```

`test.sh` starts three Mailpits on 127.0.0.1 (STARTTLS required with a login, on 59001; TLS from the start with a login, on 59002; in the clear, on 59003, each with its API ten ports up) with a certificate from the tests' own authority (`testdata/make-certs.sh`), and a PostgreSQL for the queue (59020). It runs `binx test --coverage --min 100`, then `examples/receipts.bx`.

- `smtp_test.bx` sends to Mailpit every way and reads back what arrived through its API: the exact bytes sent, and Mailpit's own reading of them (names, parts, files, tags). Wrong passwords, other authorities' certificates, certificates for another name and refused logins are checked there too.
- `odd_test.bx` plays what a real server rarely does, with pretend SMTP servers on raw sockets: wrong greetings, replies split anyhow, garbage, silence, dropped connections, 4xx and 5xx at every step, old servers without EHLO, STARTTLS refused, broken or done for real, every login, and the pool (reuse, stale connections, limits, waiting senders, closing, a sender that dies).
- `providers_test.bx` checks every request to SES, Mailgun, Postmark, Resend and SendGrid exactly (path, headers, authentication, body; SES's signature computed again from AWS's definition), and each provider's documented errors.
- `mime_test.bx`, `message_test.bx`, `address_test.bx`, `template_test.bx` and `dkim_test.bx` check the message byte by byte, every refusal, punycode against RFC 3492's examples, and DKIM against RFC 8463's example and a second implementation.
- `drivers_test.bx` and `queue_test.bx` check the log, array, failover and round robin mailers, the environment and URLs, faking, and the queue with a real worker.

## License

[Apache License, Version 2.0](LICENSE).
