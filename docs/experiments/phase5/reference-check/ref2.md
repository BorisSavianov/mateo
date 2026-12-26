
## 8. Merging

These rules are tested. They look only at the two versions in front of them. No memory of an earlier shared version is needed.

```text
latest(a, b)                    two tables of entries
  every entry of either. Where both have one, the later stamp wins.
  Equal stamps: the value whose JSON text (section 1) is larger.

seen(game)                      what a deletion remembers of a game
  fingerprint of the record without v, id, of, kind, left, now, played, review, del

better(a, b)                    two reviews of the same moves
  the one with the higher engine version, then the larger size (second pass first),
  then more entries in scores and key together, then the larger fingerprint

merge(mine, theirs)             theirs is the version from iCloud
  settings and days:
    result = theirs, plus any key that only mine has
    v = the higher of the two
    e = latest(mine.e, theirs.e)
  games: join(mine, theirs)

join(mine, theirs)
  if one or both are gone:
    both: the one with the later del.at
    one:  the gone one stays if living.del.at is not later than gone.del.at
          and seen(living) = gone.del.seen. Otherwise the living one stays.
  if neither log starts with the whole of the other:
    result = theirs, exactly as it is
    second = a copy of mine, but
      of = mine.of, or mine.id if that is null
      id = first 32 hex digits of SHA-256 over mine.id, a space, and mine's events
           up to and including the first that differs, separated by spaces
  otherwise:
    result = theirs, plus any key that only mine has
    v = the higher of the two
    log, left, now, played, pgn = from the longer log
      Same log: from the version with the later played.
    aids = the numbers in either
    review = of the reviews made from exactly these moves, the better one, or none
    notes = latest(mine.notes, theirs.notes)
    del = deletion(mine, theirs, result)

deletion(mine, theirs, game)
  both on:   on, at = the later one, seen = seen(game)
  both off:  the one with the later at
  one on:    if its at is earlier than the other's at: the other's (brought back later)
             if its seen = seen(game): it stays on
             otherwise: the other's, exactly as it was
```

- Logs are compared event by event, not letter by letter.
- **Placing a second version:** if a game with that ID already exists, the result is join(the new second version, the existing game). If that gives yet another version, it's placed the same way.
- A second version that's new or has changed is saved with `unsent = 1`, in the same transaction as the merge.
- It's shown as "Second version" only while the game in `of` is in the list.

## 9. Sending, receiving, emptying

**Changing something**

1. Save the record with `unsent = 1` and `edit + 1`.
2. Tell Apple's engine that the record has changed. For an unfinished game: at the end, when you leave the app, or a minute after the first unsent change. For a running review: when it ends or you leave it. For everything else: at once.
3. When the app starts, tell the engine about every record with `unsent = 1`. Apple's own list may have missed the last ones.

**Sending**

1. Take the record as it is now and remember its `edit`.
2. If it's saved: keep `apple`, and clear `unsent` only if `edit` hasn't changed since.
3. If iCloud has another version: receive that version as below, then send again if the record is still unsent.
4. When `unsent` is 0, clear `apple`. Keep it for the settings, for today's day record and for unfinished games. Without it, the next save is simply refused once and merged.

**Receiving** a record, whether fetched or enclosed in an error. All of it is one transaction.

1. Raise the device's last stamp to the highest one in the record. Keep the record's Apple part in `apple`.
2. If `v` is higher than this app knows: put the record in `held`, change nothing else, and don't send it. Otherwise clear `held`.
3. If we don't have the record: keep it as it is, with `unsent = 0`.
4. If ours has nothing unsent and theirs is gone: take theirs.
5. Otherwise merge. `unsent` is 1 exactly if the result's fingerprint differs from that of theirs.
6. Clear `apple` as in step 4 of sending. Update the worked-out rows, and tell an open board or review.

An open board moves on to the longer log and says "Continued on your iPhone". If there is a second version, the board keeps the one you were playing on.

**Upload again:** create the zone if it's missing, clear every `apple`, set every `unsent` to 1, forget Apple's sync state and start its engine anew.

**Emptying:** when the app starts and once a day, a game is emptied if `del.on` is true, `record.gone` is more than 30 days ago, nothing about it is unsent and no newer version is held. With iCloud off, it doesn't matter whether it's unsent. Emptying is a change like any other, so it's sent.

- Each device counts from when it first saw the deletion, by its own clock. So it doesn't matter if the two clocks differ. Only a clock that jumps ahead by weeks in the meantime empties a game early.
- The first device to finish its thirty days empties the game for both.

## 10. New versions of the app

- **The database** changes in numbered steps, each in its own transaction.
  1. If it contains a step this app doesn't know, it was opened by a newer version. The app changes nothing and says so.
  2. Before the first new step, the app makes a complete copy: it deletes a leftover temporary copy, lets SQLite's `VACUUM INTO` write a new one, and then renames it after the version it came from. A finished copy is never overwritten. If this fails, for example because the device is full, no step runs, nothing has changed and the app says so.
  3. The steps run. If one fails, the app closes the database, deletes its `-wal` and `-shm` files, puts the copy back, stops and says so.
  4. The copy stays until the next update.
- **Records** get a higher `v` only when an older app would misread or damage them. New optional keys don't need it.
- **A held record** is shown as one line in Games: "1 game needs the newer version of this app."
- **After an update**, everything in `held` is received again (section 9).
- **Tests keep** a database, a set of records and a recorded device link from every released version.

## 11. Messages between the Mac and the iPhone

Each message is a length (four bytes, the highest first) and a JSON object, at most 256 KB. Unknown kinds and keys are ignored. The connection is described in the [architecture](chess-architecture.md#mac-against-iphone).

| `k` | From | Other keys | Meaning |
|---|---|---|---|
| `hello` | Both | `link`, `lowest`, `device` | First message: the newest and oldest link version this side can speak, and its device ID. The highest one both know is used. |
| `refuse` | Both | `why`: `update-me` or `update-you` | No link version in common |
| `mine` | iPhone | `game` | After every new connection: its latest game with the Mac, the whole record, or null |
| `game` | Mac | `game`, `open`, `inv` | The official game without `notes` and `review`, or null; whether it's open; the invitation it came from |
| `invite` | Both | `inv`, and `side`, `clock`, `start`, or `game` | An invitation, with its number. To a new game, or with the record of an unfinished one to go on with. |
| `withdraw` | Both | `inv` | Taken back |
| `no` | Both | `inv` or `offer` | Invitation or draw offer declined |
| `yes` | iPhone | `inv`, `game` | Invitation accepted. If it was to an unfinished game, `game` is the iPhone's version of it, or null. |
| `yes` | Both | `offer` | Draw offer accepted |
| `made` | iPhone | `id`, `n`, `e`, `left` | Its player's move, resignation or lost time |
| `played` | Mac | `id`, `n`, `e`, `left` | An official event |
| `offer` | Both | `id`, `offer`, `n` | Draw offer, with its number |
| `ping` | Both | `id`, `n` | Sign of life, every two seconds. Without an open game, `id` is null and `n` is 0. |
| `leave` | Both | `id` | Finish later |
| `pair` | Both | `step`, `data` | Pairing with a code only, see below |

`n` is an event's place in the log, starting at 0. In `offer` and `ping` it's the length of the sender's log. `left` is the clock of the player who made the event. For an end it goes into `now`. An end by rule isn't sent, because both devices add it with the move.

The rules below are tested unless marked.

### Moves

1. The Mac's log is the official one. The iPhone's may be ahead by its player's last move, and a resignation after it.
2. Each device saves an event before sending it.
3. When the Mac gets `made`:
   - `n` is the length of its log, it's that player's turn and the rules allow the event: it adds the event and answers with `played`.
   - A resignation while the game is on, with `n` no larger than that length: the same.
   - `n` is larger: an event is missing. It ends the connection, connects again and compares.
   - Anything else: it answers with the whole `game`.
4. When the iPhone gets `played`:
   - The next event: it's added.
   - The event it already has at that place: that's the confirmation.
   - Another event in place of its last one: the Mac's came first. Its own is dropped, except that a resignation is sent again if the game is still on.
5. Nothing heard for six seconds, or a different `n` in three pings in a row: the connection counts as lost.
6. When the connection is lost, a running clock stops and is saved, the board closes, and open offers and invitations lapse. Messages from an earlier connection are ignored.

### After every new connection

The iPhone sends `mine`. The Mac compares the two logs, saves the result and answers with `game`. Only then does the board open and the clock run. If `game` doesn't arrive within six seconds, the iPhone connects again.

| The iPhone's log | The Mac's log becomes | The clocks |
|---|---|---|
| The same | As it is | Each player's clock from their own device |
| Longer | The iPhone's. This also repairs a Mac that lost its last move in a power cut. | The iPhone player's from `mine.now`. The Mac player's from `left` of their last move among the added ones, if there is one. |
| Shorter | As it is | The Mac's figures |
| Different | As it is. If the iPhone's ends with a resignation and the game is still on, that's added. | The Mac's figures. With a resignation, the iPhone player's from `mine.now`. |

The iPhone replaces the keys it gets in `game`. It keeps its own `notes` and `del`, and its review if that still fits the log.

### Clocks

7. Each device keeps the clock of the player holding it and reports it with every event. The clock runs from the moment the other side's move is on screen. Only that device can call time for its player.
8. White's first move is free: the clocks start once it's made, and it brings no increment.
9. When the game ends, the device that ends it counts its own player's running time. A clock running on the other device stops, and the time since the last move isn't counted.

### Draw offers

10. An offer counts only if `n` matches when it arrives. It stands until the other player moves or answers. The Mac records the agreement. If both have offered, it's a draw.

### Which game is open

11. Each device saves which game is open between them and the invitation it came from. It also saves the numbers of the invitations it has withdrawn and of those whose game it has left.
12. On `mine`, the Mac adds the iPhone's game if it doesn't have it. It answers with the game that's open, or if none is, with the iPhone's game as not open, or with null.
13. The iPhone shows exactly that. But if it has withdrawn that invitation or left that game, it answers `leave`.
14. So a game reopens by itself after a lost connection or a restart, and never after Finish later.
15. **Finish later** closes the game at once. `leave` is sent if there's a connection. Otherwise rules 12 and 13 settle it at the next one. A game without a move is thrown away.
16. Both players may invite. The first invitation to be accepted counts. An invitation ends when it's answered or withdrawn, when a game begins, or when the connection is lost. One that arrives while a game is open is ignored, and so is a `yes` to one that no longer stands.
17. Only the Mac creates and opens games. If an unfinished game turns out to be finished on one device, both get it as finished and not open.

### iCloud during the game

18. While the two are connected, the iPhone marks the game as unsent, but tells Apple's engine only when the connection or the game ends. (Not tested.)

If both devices make an event just as the connection breaks, and both send the game to iCloud before they meet again, the merge keeps a second version nobody needs. It can be deleted.

### Pairing

Each device has a P-256 key pair. The private half stays in its own Keychain. The public half is a Keychain item that syncs, so your own devices learn it through iCloud Keychain. A device accepts a connection only from a public key it got this way, or by a code.

**With a code,** if the other device's key hasn't arrived, for example because iCloud Keychain is off (not tested):

1. Both players choose "Pair with a code". For two minutes, each device also accepts a TLS connection from an unknown key. It carries nothing but `pair`.
2. Step 1, the iPhone: `data` is SHA-256 over the text `chess-commit-1`, the iPhone's public key, the Mac's public key and 32 random bytes it keeps to itself for now.
3. Step 2, the Mac: 32 random bytes of its own.
4. Step 3, the iPhone: its random bytes. The Mac checks them against step 1.
5. Both show six digits: the first eight bytes of SHA-256 over the text `chess-code-1`, the iPhone's key, the Mac's key, the iPhone's random bytes and the Mac's, as a whole number modulo 1,000,000, with leading zeros.
6. The players compare them, and each confirms on their own device. Step 4, both: "confirmed". A key is trusted only once both have confirmed, and it's saved on this device only.

A failed check, a "No" or the end of the two minutes throws everything away. Public keys are taken from this very TLS connection, in the 65-byte form. `data` is written as hex digits. Someone between the two devices has to choose their numbers before seeing the players', so one attempt fools them with a chance of one in a million. Bluetooth's comparison of numbers works like this too ([source](https://arxiv.org/abs/2006.16921)).

## 12. How a game ends

| End | Rule |
|---|---|
| Checkmate, stalemate | No legal move, in check or not |
| Repetition | The same position for the third time (D-032). It's the same if the pieces, the side to move and the castling rights match. An en passant square counts only if the capture is legal. |
| Fifty moves | 100 half-moves without a capture or a pawn move, unless the last one is checkmate |
| Not enough material | King against king, king and one knight or bishop against king, or only bishops that all stand on squares of one colour |
| Time | Lost, unless the opponent couldn't mate with any play. Then it's a draw, `time-material`. The test is python-chess's `has_insufficient_material`, which Lichess matches. |
| Agreement, resignation | By the players |

The same rules decide games between your devices, against the computer and on the analysis board. An imported game keeps the result in its file.
