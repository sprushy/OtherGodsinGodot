# Other Gods: Rules and Tutorial

This rules guide teaches the game in the order a new player should learn it: first how to read the screen, then how to build a legal deck, then how a turn works, then how combat, reactions, and advanced card text fit together. It follows the current in-game behavior and UI prompts; when a prompt gives a more specific instruction, follow the prompt.

## 1. Start With The Goal

Other Gods is won by reducing your opponent's Followers to 0.

Followers are your life total. Each player starts with 100 Followers. You lose Followers when your God is attacked directly, when combat goes badly for you, or when a card effect says so.

Your first job is simple:

- Protect your own Followers.
- Build a board that can attack safely.
- Use cards and Powers to create one strong turn where your opponent cannot stop the damage.

## 2. Learn The Main Menu

From the main menu, use these entries:

- Deck Builder: build and save legal decks.
- Tutorial: open interactive lessons that walk through the game step by step.
- Rules: open this full rules and tutorial reference.
- Practice vs Thor: play a local practice game when that mode is enabled.
- Multiplayer: choose a saved legal deck, create or join seeks, and watch live matches.

If you are new, open Deck Builder first, make or autofill a deck, save it, then play Practice vs Thor before going to Multiplayer.

## 3. Read A Card

Every card has a name, card type, culture, cost, and rules text.

Creature cards also have:

- STR: Strength. Used when attacking and when fighting aggressive Creatures.
- RES: Resilience. Used when defending in Defensive stance.
- SPD: Speed. Used for reaction timing, interception, and several card abilities.
- LVL: Level. Used by deckbuilding, summoning costs, and card effects.

Spells, Hexes, and Charms usually show Speed instead of creature stats. Their Speed matters when they respond to other actions.

Many cards also have subtypes such as Mage, Warrior, Dragon, Spirit, and Aerial. Card effects can check a card's subtypes and its separate culture, such as Norse or Ancient.

Some subtypes also count as broader subtypes. For example, Porcine counts as Animal, Raven counts as Avian, Animal, and Aerial, and Knight and Archer count as Warrior. Metamorphosis lets you choose a subtype combination from the creatures in your starting decklist, including Reinforcements. While the Aura is active, this typing replaces the subtypes of face-up creatures on both sides of the field, including creatures that enter play or turn face up later. Affected creatures keep their culture and regain their underlying subtypes when the Aura ends.

When a card effect uses division or asks for half of a value, round down unless the card specifically says otherwise. Card details surface this as the Fractions keyword: any ability that produces a fraction shows it, and its reminder text states that Other Gods rounds down.

## 4. Know The Card Types

Gods start on the board in your God Slot. They are your identity for the match and often define your deck's culture and plan. Gods cannot be attacked as normal Creatures. Attacks aimed at a God damage that player's Followers.

Powers start face-down in your Power Slots. You pay mana to unlock them. Once unlocked, they provide passive effects or activated abilities.

Creatures are your main board presence. They attack, intercept, move, change stance, hold Equipment, and use abilities.

Most Spells go to the Graveyard after they resolve. Aura Spells stay face up on the field and apply their effects while active.

Hexes are prepared face-down on the board and usually trigger automatically when their condition is met.

Charms are reactive cards. Some can be prepared on the board, and some can be played from hand during priority windows.

Equipment attaches to Creatures, usually changing stats or granting abilities. Unequipped Equipment can sit on the board until picked up or destroyed.

Structures stay on the board and provide ongoing value. They can be attacked and usually use RES to survive.

## 5. Build Your First Legal Deck

A legal deck contains:

- Exactly 1 God.
- Up to 3 Powers.
- At least 40 regular cards.

Regular cards are Creatures, Spells, Hexes, Charms, Equipment, and Structures. Gods and Powers do not count toward the 40 regular-card minimum.

You may also register a side deck called **Reinforcements**:

- Its maximum size is one-third of your regular main-deck cards plus Powers, rounded down.
- Your God is not included in that calculation and cannot be placed in Reinforcements.
- For example, 40 regular cards plus 3 Powers allows up to 14 Reinforcements.
- Copy limits apply across the main deck and Reinforcements together.

Copy limits:

- Regular non-Legendary cards: up to 3 copies.
- A specific Legendary card: 1 copy.
- Total Legendary cards in the main deck: 1 for every 10 regular cards. A 40 regular-card deck can have up to 4 Legendaries.

Culture rules:

- Powers must match your God's culture or be Neutral.
- Some Gods have stricter culture-locked deckbuilding. If the deck builder marks a card unavailable, trust the warning.

First deck recipe:

1. Pick a God that looks fun.
2. Add 2 or 3 compatible Powers.
3. Add 16 to 20 Creatures so you can always contest the board.
4. Add a few Spells or Charms for interaction.
5. Add a few Hexes if you want defensive traps.
6. Add Equipment only if you have enough Creatures to carry it.
7. Press Save Deck when the deck builder says the deck is legal.

### Match Formats

Multiplayer seeks can be Bo1 rated, Bo1 unrated, Bo3 rated, or Bo3 unrated.

In Bo1, a single game decides the match. In Bo3, the first player to win two games wins the match.

In games between players, either player may offer a draw from the game menu. If the opponent accepts, the game ends immediately in a draw with no winner; in Bo3 the drawn game awards no wins and the series continues with the next game. Declining leaves the game unchanged.

After game 1 and, if needed, game 2, both players may move cards between their main deck and Reinforcements. The registered card pool stays the same, but the main deck does not need to stay the same size. The submitted main deck and remaining Reinforcements must still satisfy every normal deck construction rule before the next game can begin.

### Ranked Progression

Rated matches on the dedicated server count toward rank when both humans sign in to separate accounts or a signed-in player faces a server bot. Bo1 and Bo3 each have their own rank, stars, and win streak. A Bo3 counts once, when the series ends. Unrated games, practice games, and matches abandoned by the server leave rank unchanged. A completed forfeit counts as a loss.

The dedicated lobby keeps an unrated Bo1 and a rated Bo1 bot challenge open. For signed-in players, it picks with equal probability among the available bots in the player's current league and the leagues directly above and below it, so a Bronze player is equally likely to face an Iron, Bronze, or Silver bot by total stars. If no bot is available in that band, the closest available league is used. A fresh bot starts at zero stars and sits inside the band for Iron and Bronze players. Rated bot challenges for Iron III players prefer a system bot eliminated in a challenger trial. Other Iron and Bronze players may face one once after a loss. If none are available, the lobby uses regular matchmaking. **View Bot Matches** shows live bot games and completed battles. The **Ladder** tab has standings for both rated formats. The Bo1 standings include player accounts and ranked bots. Select a bot to see its deck. A ladder row's rank, stars, W/L/D record, main gods, and recent matches are all filtered to the selected format.

A bot list gains one star for a rated win — two stars starting with its third consecutive win through Gold, mirroring the player streak rule — and loses one for a rated loss, down to zero. A loss or draw also resets the bot's streak. Bo3 results double the stars gained or lost, so a Bo3 win on a streak through Gold awards four stars. Bot-vs-bot games update both bots. They pair bots whose leagues are the same or adjacent; when no such pair exists, the closest available pairing is used instead. Self-play can explore with fresh decks when a god has an open roster or trial slot. Its exploration chance is 5% while any god has fewer than ten eligible ladder bots in that format, and 25% once every god has ten. Once a god has ten system bots with at least eight rated results each, those ten hold the regular system slots. A fresh exploration deck can enter a single challenger trial when the slot is open. Community bots join both ladders on submission and keep their spots regardless of performance. A creator can quarantine their own bot to pause matchmaking while keeping it searchable. The weakest incumbent by ladder rank sits out while the challenger catches up to its match count. The better win rate keeps the slot, with draws counting as half a win and stars breaking ties. The incumbent keeps the slot on an exact tie. A challenger is removed early if winning every remaining match would still leave it behind. A failed challenger or displaced incumbent enters quarantine. The weak matchmaking pool holds up to seven quarantined bots per god. Additional trial eliminations keep their records outside matchmaking. A bot in weak matchmaking leaves that pool once it reaches a 60% win rate over at least three matches, and can rejoin the ladder if a slot is open.

Iron has three divisions, from III to I. Bronze, Silver, Gold, Diamond, and Ascendant each have five divisions, from V to I. Every division takes three stars to advance. A player or bot with no rated results starts at Iron III with 0/3 stars. Once you reach Divine, you can keep earning stars.

Win a match to earn one star. Starting with your third consecutive win, wins through Gold earn two stars. A loss or draw ends the streak. You keep all your stars in Iron and Bronze. Starting in Silver, a loss costs one star, with rank floors at Divisions V and III and a Divine floor at zero stars. Draws leave your stars unchanged. Bo3 wins and losses count double for stars.

Season 2 resets the Bo1 and Bo3 ladder records to 0–0–0. Players and bots that finished Season 1 at Gold or higher in a format start that format at Silver V. Everyone else starts at Iron III. The opening roster includes each god's top four system bots in each format, its best win/loss ratio above 20 matches, every system bot at 2.5:1 or better, and all community bots. A bot that qualifies in either format enters both. An undefeated bot needs at least three wins to qualify through the 2.5:1 rule. The opening roster can exceed ten system bots per god until at least ten system bots have eight rated results each. The ladder profile shows the final Season 1 rank and record on a separate line. Returning players see their old rank, stars transferred, and starting rank on their first Arena visit.

## 6. Understand The Battlefield

Each player has these zones:

- God Slot: your God.
- Power Slots: up to three face-down Powers.
- Frontline: seven front lanes. Your Frontline is where attacks start.
- Reserve: seven back lanes. Reserve Creatures are safer but usually cannot attack.
- Hand: cards you can play.
- Deck: your draw pile.
- Graveyard: destroyed and spent cards usually go here.
- Abyss: the exile zone. Cards in the Abyss are removed from normal play.

Think of each Frontline slot and the Reserve slot behind it as a lane. Lane position matters for movement, nearby Equipment actions, and many card effects.

## 7. Start Of Game

At the beginning of a normal match:

1. Each player places their God in the God Slot.
2. Each player places selected Powers face-down in Power Slots.
3. Each deck is shuffled.
4. Each player draws 5 cards.
5. Starting player is chosen.
6. The second player receives +2 mana as compensation.

You do not need to do this manually. The game sets up the match for you.

## 8. Your Turn Flow

Each turn starts by opening an Upkeep choice window before other normal actions. After that, the implemented turn flow moves through Main, Combat, and End.

Upkeep is the beginning-of-turn window. Your once-per-turn actions reset, upkeep effects happen, and you choose a resource option or a special upkeep option if one is available.

Main Phase is where you play cards, unlock Powers, activate abilities, summon Creatures, prepare Hexes or Charms, move Creatures, and set up attacks.

Combat Phase is where eligible Frontline Creatures attack.

End closes your turn and passes play to the opponent. If you have more than 7 cards in hand, the game asks you to discard down to the hand limit before the turn ends.

The most important beginner habit is to use Main Phase to build a board before making risky attacks.

## 9. Choose Upkeep Resources

During the Upkeep window, you usually choose one of these resource options:

- Gain 4 mana.
- Click your deck to draw 1 card.

Click either deck to inspect it in draw order. While you can choose **+1 card** during upkeep, right-click your deck to inspect it. Both players can see primed and shelved positions in the deck until it is shuffled. You always know your own primed and shelved cards; your opponent only sees a primed or shelved card's identity if it was public information when it entered the deck — for example, a face-up card on the field sent to the deck by Mummu or Askelladen's Tactical Retreat, or a card an effect explicitly revealed. Otherwise it appears face down, like the rest of the deck. Publicly known deck cards stay viewable until the deck is shuffled, and a known card that is drawn or added to hand is treated as revealed in hand.

At the start of upkeep, you normally gain 1 automatic mana immediately, before choosing a resource option. Choosing mana then adds 4 more mana; choosing a card adds no further mana.

The very first turn of the game has no automatic mana. God Death also removes the automatic mana. Neither changes the resource options: you still choose 4 mana or 1 card.

God Death applies when you no longer control a face-up God on the field after having had a God in play during the match. You gain 1 less automatic mana and lose 7 Followers at upkeep. A sleeping face-up God still counts, and your Powers remain usable. Starting without a God, as in some story encounters, does not trigger God Death.

**Fatigue** sets in from turn 98. At each upkeep from that point on, the turn player loses 7 followers. Every 7 turns the loss grows by another 7: turns 98–104 cost 7 followers, turns 105–111 cost 14, turns 112–118 cost 21, and so on. Long games become increasingly dangerous, so plan to finish before Fatigue grinds you down.

Choose mana when you have several cards you can play. Choose draw when your hand is weak, empty, or missing threats.

## 10. Spend Mana

Mana is used to:

- Play cards from hand.
- Summon Creatures.
- Unlock Powers.
- Activate abilities.
- Pay extra costs listed by cards.

Some cards also ask for additional costs such as discarding, sacrificing, banishing, or shelving cards. If you cannot pay every required cost, you cannot take that action.

## 11. Play Your First Creature

Creatures can be summoned to the Frontline or Reserve if the target space is legal and empty.

When you summon a Creature, choose a stance:

- Aggressive: face-up and ready to attack if eligible.
- Defensive: face-up and better at blocking.
- Stealth: face-down Defensive mode.

You may only perform one normal Creature summon per turn unless a card grants an extra normal summon. That normal summon spends one Minor Action from the summoned Creature. A Stealth summon also spends a Major Action. While Heavy Snow is face-up and its effects are active, creatures must be summoned on the Reserve line, including effect summons.

Creatures do not have summoning sickness. If a Creature is otherwise eligible, it can act on the turn it enters the board. However, no Creature can attack on turn 1, and a Creature summoned after your first attack of the turn resolves cannot attack that turn.

## 12. Use Creature Actions

Each Creature normally gets:

- One Minor Action per turn.
- One Major Action per turn.

Minor Actions include:

- Move to an adjacent empty zone.
- Change stance.
- Pick up friendly unequipped Equipment in reach.

Major Actions include:

- Attack.
- Steal or destroy enemy unequipped Equipment when allowed.
- Use a major activated Creature ability.

Some cards grant extra actions or use special action rules. The card text wins when it gives a specific exception.

## 13. Learn The Three Creature Stances

Aggressive is the attacking stance. A Creature must be face-up and Aggressive to declare an attack. It normally attacks from the Frontline. Creatures with Ranged may also attack opposing Creatures and Structures from the Reserve line. Aggressive Frontline Creatures can also intercept attacks aimed at Followers.

Defensive is the blocking stance. Defensive Creatures use RES when attacked, and a face-up Defensive Creature can intercept regardless of Speed.

Stealth is face-down Defensive mode. A Stealthed Creature is hidden from the opponent until revealed. A normal Stealth summon uses both the Creature's Minor Action and Major Action, so it is safer but more committal than a face-up summon. A Stealthed Creature is not face-up, so it has to match an attack's Speed to intercept.

Beginner rule of thumb:

- Put attackers in Aggressive.
- Put protectors in Defensive.
- Use Stealth when you want the opponent to guess what you prepared.

## 14. Prepare Hexes And Charms

Some non-Creature cards can be prepared face-down into an empty Frontline or Reserve slot.

Prepared Hexes are traps. They usually watch for a condition, then trigger automatically.

Prepared Charms give you a visible commitment to a future reaction. They can protect important lanes or threaten a response during combat.

Prepared cards occupy board space, so do not fill every lane with traps if you still need room for Creatures.

## 15. Unlock Powers

Your Powers begin face-down. To use one, pay its unlock cost.

Unlocked Powers can provide:

- Passive effects that stay active.
- Activated abilities you can use by paying their costs.
- Special timing options described on the card.

Power timing matters. If a Power helps your board every turn, unlock it early. If it is a surprise or finisher, wait until the turn you need it.

## 16. Use God Abilities

Your God often has a passive identity and sometimes an activated ability.

God abilities can shape the entire deck. A God that rewards Warriors wants many Warriors. A God that unlocks a special Active God wants a deck that can pay or enable that plan.

If your God has Champion's Call, it can summon that God's matching Active God. This counts as your normal summon for the turn. Shelving cards from your hand can help pay toward that summon cost when the ability says so. Halve the Follower damage dealt by the Active God summoned this way.

## 17. Attack Basics

To attack:

1. Choose an eligible Aggressive Creature in your Frontline.
2. Choose a legal target.
3. The attack goes on the stack.
4. The opponent may respond or intercept if able.
5. The attack resolves if it is not stopped.

An attacker must be a face-up Creature you control, in your Frontline, in Aggressive stance, able to spend a Major Action, not Sleeping, not blocked by a cannot-attack status, and not summoned after your first resolved attack of the turn. A Stealthed Creature must switch to Aggressive before attacking. Dragging it onto a target changes its stance first, then declares the attack if it is still legal. The game also blocks all attacks on turn 1. Some cards, such as Red Cap, cannot be prevented from attacking: they ignore cannot-attack statuses and attack restrictions, but still must meet all other attack requirements.

Legal targets usually include:

- Enemy Creatures.
- Enemy Structures.
- The enemy God, which means damage to Followers.

Reserve Creatures are protected from many direct melee attacks. Use lane position, abilities, or effects to get around defensive setups.

Each applicable halving effect divides Follower damage by 2. Round down after applying all halving effects, before Guard. For example, 31 Follower damage with two halving effects becomes 7 (31 ÷ 2 ÷ 2, rounded down).

## 18. United Front Attacks

If you have another eligible Creature, two Creatures can attack together as a United Front.

The attacking Creatures combine their Strength for that attack. Apply any Follower damage halving effects to the combined damage.

Use United Front when:

- One attacker cannot destroy the target alone.
- You need one decisive attack more than several smaller attacks.
- You can afford to commit both attackers.

Be careful: committing multiple attackers can leave fewer Creatures ready to defend.

## 19. Interception

Before an attack resolves, the defending player may be able to intercept. An intercepting Creature steps in and becomes the defender.

Interception depends on protected target depth, interceptor row, stance, Speed, statuses, engagement restrictions, and card abilities.

Core interception rules:

- Sleeping Creatures and Creatures with cannot-intercept statuses cannot intercept.
- A face-up Defensive Creature can intercept regardless of Speed.
- Any other interceptor must be at least as fast as the declared attack unless an ability lets it ignore Speed.
- The interceptor must be able to engage the attacker. Incorporeal and similar restrictions still apply. Restrictions phrased as "cannot be attacked" (such as Dodge or Wingfoot) do not stop interception, because intercepting is not attacking.
- Aggressive interceptors require a deeper protected target than Defensive interceptors.
- Frontline Aggressive Creatures can normally intercept attacks aimed at Followers or the God.
- Frontline Defensive Creatures can normally intercept attacks aimed at the Reserve, Followers, or the God.
- Reserve Defensive Creatures can normally intercept attacks aimed at Followers or the God.
- Reserve Aggressive Creatures can intercept only with Reach.
- Reach lets a Creature ignore the interceptor's row, stance, and target depth when intercepting for targets covered by its ability.

Interception is how defensive boards keep Followers alive.

## 20. Resolve Creature Combat

Combat compares different stats depending on the defender.

Aggressive vs Aggressive:

- Attacker STR compares to defender STR.
- Higher STR destroys the lower STR Creature.
- The controller of the destroyed Creature loses Followers equal to the difference.
- If tied, both are destroyed.

Attacking into Defensive:

- Attacker STR compares to defender RES.
- If STR is greater, the defender is destroyed.
- If STR is lower, the attack fails. The attacker's controller loses Followers equal to the difference, and the defender's controller gains that many Followers.
- If tied, neither Creature is destroyed.

This is why Defensive stance is strong against reckless attacks.

## 21. Attack Followers Through The God

Gods are not normal combat bodies. When you attack the enemy God, you are really attacking their Followers.

The defender may still intercept if they have an eligible Creature. If they cannot intercept, the attack damages Followers.

A common win pattern is:

1. Force or remove interceptors.
2. Put a strong Creature or United Front in the Frontline.
3. Attack the enemy God for direct Follower damage.

## 22. The Stack

Many actions do not resolve immediately. They go onto the Action Stack first.

Examples:

- Playing a Spell.
- Activating an ability.
- Declaring an attack.
- Playing a reactive Charm.

When actions resolve from the stack, the most recent action resolves first. This is called Last In, First Out.

Simple example:

1. You play a Spell.
2. Opponent responds with a Charm.
3. Both players pass.
4. The Charm resolves first.
5. Your Spell resolves second if it is still legal.

## 23. Priority

Priority is the chance to respond before an action resolves.

After a player takes an action that uses the stack, the opponent gets Priority. Players can pass Priority back and forth. When both players pass consecutively, the top action on the stack resolves.

Responses usually must have Speed 2 or higher, and must be equal to or faster than the action they answer.

If the game prompts you for Priority, ask:

- Do I have a Charm, ability, or prepared card that helps right now?
- Is this action dangerous enough to spend a response?
- Can I wait and answer something more important later?

Passing is often correct. You do not need to respond to everything.

## 24. Speed

Speed appears on Creatures and on many reactive cards.

Speed affects:

- Whether a response is fast enough.
- Whether a Creature can intercept an attacker. A face-up Defensive Creature intercepts regardless of Speed.
- Whether some attacks or abilities can target or engage a card.

Fast cards are good at forcing action. Slow cards are often stronger once they resolve but easier to answer.

## 25. Equipment

Equipment can be attached to Creatures to change stats or grant abilities.

Useful patterns:

- Put attack Equipment on a fast Aggressive Creature.
- Put resilience Equipment on a Defensive interceptor.
- Protect a key equipped Creature with Charms, Hexes, or lane position.

Unequipped Equipment on the board is vulnerable. Creatures may be able to pick it up with a Minor Action, and enemies may be able to destroy it with a Major Action.

## 26. Structures

Structures stay on the board and usually provide ongoing effects.

Structures have RES and can be attacked. If a Structure is central to your plan, defend its lane. If an enemy Structure is taking over the game, attack it before it generates too much value.

You may only summon one Structure per turn. Card effects that summon a Structure (rather than playing it normally from your hand) do not count against this limit.

## 27. Graveyard And Abyss

The Graveyard is where destroyed Creatures and spent cards usually go.

The Abyss is the removed-from-game zone. Cards with Void or cards hit by Void effects go there instead.

Some decks use the Graveyard as a resource with resurrect or return effects. Other decks use the Abyss to deny those plans.

## 28. Keywords And Status Effects

Cards explain their own rules text, and keyword hints appear in card detail views. Learn these common words first:

- Friendly means cards you control, including the card with the ability if it qualifies.
- Allied means other cards you control. For example, Asaruludu's Guardian protects your other Ancient creatures from opposing targeted effects on your turn or during combat.
- Void: send a card to the Abyss.
- Immortal: cannot be destroyed.
- Sleep: the Creature cannot take actions or intercept.
- Paralyze: the Creature cannot move, switch stance, attack, or intercept.
- Mute: suppresses all abilities while applied. Muted Powers cannot be unlocked or activated. Mute can also cancel an activation on the stack, as with Spell Demolition and Banishment. Some effects specify a narrower scope, such as Storm muting only non-passive Creature abilities.
- Passive: always active while the card remains in play.
- Impact: triggers when the card enters the field from your hand.
- Activate: use an activated ability.
- Unlock: pay to turn on a Power.
- Relock: turn an unlocked Power face-down again.
- Resurrect: return a destroyed card from Graveyard to field.
- Prime: put a card on top of a deck. Its identity is visible to a player only if it was already public information (revealed, or sent from a face-up card or public zone); otherwise the owner knows it alone. A publicly known primed or shelved card stays visible in the deck until it is shuffled, and stays revealed if it is drawn or added to hand.
- Shelve: put a card on the bottom of its owner's deck.
- Mill: put cards from the top of a deck into the Graveyard.
- Search: look through your deck for a card, then shuffle.
- Acquire: add a card to your hand.
- Dodge: cannot be attacked by lower-speed Creatures.
- **Reach** lets a Creature intercept regardless of position.
- **Ranged** lets a Creature attack opposing Creatures and Structures from the Reserve line while Aggressive. All Archers have Ranged. Direct attacks on Followers still require the Frontline.
- Incorporeal: can only engage or be engaged by Spirits or Mages, and is immune to Sleep and Poison.
- Slay triggers when a card destroys another creature in combat. A Slain trigger occurs when the card itself is destroyed in combat and sent to the Graveyard.
- Slain means a card was destroyed in combat and sent to the Graveyard. Combat destruction also includes cards sent to the Abyss by effects such as Asag's Class Rend.
- Stone Skin prevents a creature from being Slain. Asag's Class Rend can still Void it in combat.
- Destroyed triggers require destruction; sacrificing a card is not destruction.
- Perish triggers whenever a card is sent from the field to the Graveyard, including when it is sacrificed.
- Status: an ongoing condition on a card.

When a card and the general rules disagree, follow the specific card text.

## 29. A Safe First Turn

If you are going first:

1. Take mana unless your hand badly needs a card.
2. Summon one solid Creature.
3. Prefer Defensive or Reserve placement if the opponent can punish you.
4. Unlock a Power only if it helps immediately or defines your next turn.
5. End turn with at least one way to protect Followers if possible.

If you are going second:

1. Use the +2 mana advantage to catch up.
2. Answer the opponent's first threat or build a bigger one.
3. Keep enough defense to stop an early God attack.
4. Prepare a Hex or Charm if your hand supports it.

## 30. A Basic Midgame Plan

In the middle turns, your goal is to turn board presence into pressure.

Follow this loop:

1. Check your Followers and the opponent's Followers.
2. Check which enemy Creatures can intercept.
3. Decide whether you are attacking board, Structures, or Followers.
4. Spend mana before combat if it makes attacks safer.
5. Attack only when the result helps your plan.
6. After combat, leave defenders or reactions ready if the game allows it.

The best turn is not always the turn with the most attacks. It is the turn that leaves your opponent with the fewest good answers.

## 31. Multiplayer Flow

Before entering Multiplayer, save a legal deck in Deck Builder.

In Multiplayer:

1. Choose your saved deck.
2. Refresh seeks to view open rooms and live matches.
3. Create a seek if you want an opponent to join you.
4. Join an open seek if you want to play immediately.
5. Ready up when the room asks you to.
6. Use reconnect/resume controls if a match is interrupted.

Spectating live matches can be useful. Watch where experienced players spend mana, when they pass Priority, and how they protect Followers.

## 32. Practice Plan

For your first practice game, focus on one lesson at a time:

Game 1:

- Summon Creatures.
- Change stance.
- Attack the enemy God at least once.

Game 2:

- Try Defensive interceptors.
- Prepare a Hex or Charm.
- Practice passing Priority when you do not need to answer.

Game 3:

- Unlock all your Powers.
- Use at least one activated God or Power ability.
- Win by clearing interceptors before attacking Followers.

## 33. Common Beginner Mistakes

Do not attack a Defensive Creature with too little STR. If your STR is lower than its RES, you lose Followers and the defender gains Followers.

Do not leave Followers undefended when the opponent has Aggressive Frontline Creatures.

Do not fill every board slot with prepared cards. You still need Creatures to attack and intercept.

Do not unlock Powers just because you can. Unlock them when they improve this turn or the next turn.

Do not spend every response immediately. Save fast cards for actions that actually matter.

Do not forget board position. Row affects interception, while lane affects movement, nearby Equipment actions, and many card effects.

## 34. Full Match Checklist

At the start of your turn:

- What is my Follower total?
- Can the opponent kill me next turn?
- Which upkeep option do I need?

Before playing cards:

- What is my main threat this turn?
- Which enemy card stops that threat?
- Do I need mana for Priority responses later?

Before attacking:

- Which enemy Creatures can intercept?
- Are they faster than my attacker?
- Am I attacking STR or RES?
- What happens if the opponent has a Charm?

Before ending the turn:

- Can I protect my Followers?
- Are my key Creatures in the right stance?
- Did I leave a better action unused?

## 35. Quick Glossary

Aggressive: a face-up stance focused on attacking.

Abyss: removed-from-game zone.

Charm: reactive card, often playable during Priority.

Defensive: a face-up stance focused on blocking with RES.

Followers: your life total.

Frontline: the row where normal attacks are declared.

God: your identity card and the target for direct Follower damage.

Graveyard: normal discard and destruction zone.

Hex: prepared trap card.

Interception: a defender steps in to take an attack.

Mana: resource spent to play cards and use abilities.

Power: face-down deckbuilding card that can be unlocked.

Priority: a player's chance to respond before stack actions resolve.

Reserve: back row used for protection, setup, and some interception.

Stack: the ordered pile of pending actions.

Stealth: face-down Defensive stance.

United Front: two eligible Creatures attack together.

## 36. What To Learn Next

Once the basics feel natural, start studying individual cultures and Gods. Each God changes what a good deck looks like.

A strong player knows the universal rules. A dangerous player knows when their deck breaks those rules.
