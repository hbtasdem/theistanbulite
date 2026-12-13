# Story thread: Deniz's list

**Status:** draft for review. Nothing here is built yet.

## The problem

Right now the layover is a set of places and tip cards with nothing linking them.
You see the tower, you get a fact card, you pass the simit cart and get a toast.
There is no reason to go from one spot to the next.

## The fix in one line

Before you land, a friend who grew up in Istanbul texts you a list of things to do
for them. The list is why you go to each place, and each item you finish gets a
reply from them. The tips come from that friend, not from an info card.

## Who sends the list: Deniz

- **Deniz** grew up in Galata, in a flat above a bakery near the tower. They moved
  abroad for work years ago and haven't been home for a long time.
- They're the player's friend. It doesn't matter where the two of them met. A friend
  works for any player, Turkish or not, and it matches where the game came from
  (friends who aren't Turkish asking "what should I do on my IST layover?").
- Deniz is gender-neutral (it's a common Turkish name for anyone), and the game
  never uses a pronoun for them, so players can picture whoever they like.
- Deniz is never seen in the game, only heard through the phone. That keeps the
  art budget small and makes the postcard at the end feel like it's really going
  to someone.
- Deniz is the "Istanbulite" in the title. The list is Deniz teaching you to be one.

## When it arrives

At the end of Chapter 0, while the plane taxis, the phone comes off airplane mode
and buzzes once. That's one message and one list. Nothing else gets added to the
opening, so it still fits in 60 seconds.

> **Deniz:** wait, you have a layover in ISTANBUL?? ok. do these for me. 🙏

The list then appears as a note on the phone, titled "for Deniz".

## The list

You can do the items in any order, and you don't have to finish them all. Each one
fits a level the game already has or has planned.

| # | Item, in Deniz's words | Where | Real tip it carries |
|---|---|---|---|
| 1 | "grab a simit the second you land. you'll need it" | IST hall, Simit shop (Chapter 1, already in the hall) | What simit is and how locals eat it |
| 2 | "say hi to Hasan amca, the simit seller by the tower. and his cat" | Galata Tower square (the simit cart in the Galata spike) | How you address an older man; street cats |
| 3 | "watch the sun go down from up high" | Galata Tower | Go about an hour before sunset; expect a queue (the tower card we already have) |
| 4 | "drink tea where I used to, at the bottom of the hill" | Karaköy, the walk down from Galata | Tea in tulip glasses, no milk; ask for *açık* if you want it lighter |
| 5 | "send me a postcard before you fly" | Your gate (every mode) | None. This is where the day comes together |

Items 1, 2, 3 and 5 are covered by the vertical slice (airport zone and Galata).
Item 4 can wait until we build the Karaköy level.

**Rules for the list**

- **Item 5 always comes last, and it happens at the gate.** When the layover clock
  says it's time to head to the gate, the screen doesn't just say "go to your
  gate". It says "write Deniz's postcard at your gate". The reminder that keeps
  people from missing their flight becomes the ending of the story (pillar 1).
- **Items that don't fit your time are greyed out with a kind line from Deniz**,
  never a red lock, using `Layover.can_fit()` as we do now.
- **Not finishing is fine.** Deniz's last reply thanks you for what you did and
  doesn't mention what you missed (pillar 3).

## Deniz's voice

**Rules**

- Writes like a text message: short, all lowercase, a few emoji, no long paragraphs.
- One real tip per message, slipped in the way a friend would say it, not as a fact.
- Uses one Turkish word at a time and explains it on the spot (*amca*, *açık*,
  *afiyet olsun*).
- Warm and a bit homesick, never sad for long. Teases you, never makes you feel guilty.
- Always on your side about the flight. Deniz would rather you skip something than
  run for the gate.

**Sample messages**

Item 1, the simit at IST:
> **Deniz:** ok you found it. tear it, don't bite it like a bagel. it's even better with tea and a bit of white cheese
> **You:** it's so good
> **Deniz:** I know. afiyet olsun 🥯 (= enjoy your meal)

Item 2, the simit seller at the tower:
> **Hasan amca:** Deniz?! The little one who used to steal sesame seeds off my tray! Tell them I said hi.
> **Deniz:** HE REMEMBERS ME 😭 *amca* means uncle. it's how you talk to any older man here, he'll love that you used it
> **Deniz:** is Susam still fat? don't answer that

Item 3, sunset from Galata:
> **Deniz:** ok I'm jealous. the water on the left is the Golden Horn, the wide one is the Bosphorus. my grandma could name every mosque from up there. I can do three

Item 4, tea in Karaköy:
> **Deniz:** two glasses minimum, that's the law. if it's too strong just say *açık*, it means light. nobody will judge you (they will a little)

An item that doesn't fit your time:
> **Deniz:** no sunset today, your flight wins. save it for the stopover 😉

Time to head to the gate:
> **Deniz:** ok, gate time. write me that postcard from there, I'm not letting you miss your flight because of me

The postcard reply (the ending):
> **Deniz:** got it. I'm putting it on my fridge. you're basically an Istanbulite now 🧡

## The simit moment

**Now:** walking next to the cart in the Galata spike shows a "+1 Simit stamp
collected" toast. There's no person and no reason to be there.

**With the thread:**

- The simit runs through the whole day. You get your first one at IST (item 1),
  you meet the man who sold Deniz theirs (item 2), and it can end up in the
  postcard photo.
- The cart gets a seller, **Hasan amca**. Walking up to him plays one short line
  (above) instead of the toast. This is the first time the city talks back to you.
- You still get the simit stamp, but it shows up as a tick on Deniz's list, not as
  a separate toast.
- In the airport, the plan's lounge "tea and simit" mini-game can count for item
  1 for players who have lounge access.

## The cat: Susam

**Now:** the Galata spike has three cats that wander around and sit. They look
lovely but they aren't part of anything.

**With the thread:**

- One of the three becomes **Susam** ("sesame"), Hasan amca's cat. She's named
  after the seeds she waits for under the cart. Give her one colouring no other
  cat has, so players can spot her.
- **Susam shows you the way without an arrow.** Once you've said hi to Hasan amca,
  Susam walks ahead of you to the tower and sits by the door. The other two cats
  keep wandering like they do now.
- **Tapping her is optional.** She blinks slowly and the phone gets one tip from
  Deniz: "street cats here belong to the whole street. neighbours feed them. let
  her come to you". That's true and useful in real life too (pillar 4).
- **She's in the postcard if you want.** If you took a photo with her, it's one of
  the postcard images you can pick (pillar 5).
- She's Hasan amca's cat, so she stays in Galata. She's a reason to come back,
  not a pet you have to look after (no grinding).

## Airport-only mode (passengers who can't leave)

This is the "Stay in the airport" choice in Chapter 1. The plan's cozy story mode
lets you walk the city levels inside the game.

- **It's the same list.** When the player chooses to stay, Deniz says:
  > **Deniz:** can't leave the airport? fine, then I'll walk you through it. close your eyes. ok open them, you're in Galata
- Items 1 and 5 happen in the real airport as usual. Items 2 to 4 are played in
  the game's Galata and Karaköy levels, the way the plan already describes story mode.
- The replies are mostly the same, with small changes ("next time, for real. Hasan
  amca will still be there").
- Real check-ins later earn the bonus the plan already gives, and Deniz notices: "wait,
  you actually WENT?? 😭"
- Express mode (under 2 hours) gets a list with only items 1 and 5. Deniz says so
  up front: "short one? just two things then".

## What changes when we build this (for later, not this PR)

- A small "for Deniz" app on the phone (the list) and a messages app for the replies.
- `data/dialogue/deniz.json` for every Deniz line, so the copy can change without
  touching code. `data/quests/deniz_list.json` for the items.
- In Galata: Hasan amca at the cart, Susam's walk to the tower, and the list tick
  instead of the simit toast.
- The gate screen becomes the postcard screen.

## Open questions for Bae

1. **Friend or grandparent?** This draft uses a friend (Deniz) because it works for
   any player. A grandparent feels even warmer, but only makes sense for players
   with Turkish family. Deniz's grandma is mentioned once (item 3) to get a little
   of both.
2. **Should Deniz ever reply live?** For example, "Deniz is typing…" after you send
   the postcard. It's cute, but it adds a few seconds of waiting.
3. **Returning players.** On a second layover, does Deniz send a new list (for
   Balat, Kadıköy, the ferry)? That could give returning players a reason to come
   back, alongside the Istanbul home.
