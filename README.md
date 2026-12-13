# Blackjack-Lua-Roblox

Lightweight Blackjack backend handler, built for Roblox. Uses events to communicate between the client and server, as well as using events to update the server on the game progress/important actions that have taken place. <br />
<br />
Please note that all forms of playable gambling are against Roblox TOS, regardless of if there are rewards involved. This was created for fun.<br />

## Create a Blackjack Game Instance
The `new()` constructor takes 11 positional arguments - the only required one is the first for `tableName`. Any unfilled options will be given a default value.
```lua
local serverScriptService = game:GetService("ServerScriptService")
local blackjack = require(serverScriptService.Blackjack)

-- These values are the default that will be used if they are not specified on the constructor call.
local tableName = "Table 1"
local deckAmount = 4
local maxPenetration = 0.6
local maxPlayTime = 20
local autoWinAmount = 6
local dealDelay = 0.395
local defaultBet = 10
local minBet = 1
local maxBet = 100
local bettingTime = 20
local initialPlayers - {}

local blackjackGame = blackjack.new(tableName, deckAmount, maxPenetration, maxPlayTime, autoWinAmount, dealDelay, defaultBet, minBet, maxBet, bettingTime, initialPlayers)
```

You can also simply call the constructor with just a table name.
```lua
local serverScriptService = game:GetService("ServerScriptService")
local blackjack = require(serverScriptService.Blackjack)

local tableName = "Table 1"

local blackjackGame = blackjack.new(tableName)
```

## Constructor Parameters and Object properties
These can be changed after initialization, however their validity is not checked and can cause errors if incorrectly set. <br />
Constructor parameter names are the same as their corresponding object property.<br />

### tableName: string
The name of the table. Must be unique.<br />

### deckAmount: number
The amount of decks to use in a set. 4 is default, and is the minimum recommended.<br />

### maxPenetrationPercent: number
The percentage of the set that can be used before the set is shuffled. 0.6 is default. 
 - There is no recommended amount for this - a lower percentage means a much less predictable game and less card counting possibilities. <br />
 
### maxPlayTime: number 
The maximum amount of time (in seconds) a player has to decide on an action during their turn. 20 is default, with 10 being a recommended minimum. <br />

### autoWinAmount: number
The amount of cards a player needs to pull to automatically win that hand, assuming their total is below 21.
 - 6 Is the default, however 7 can be used for a lower posbility of this happening. Anything above 7 is borderline impossible unless a larger deck amount is used.
 - It should also be noted that even at 6, this is still an extremely unlikely scenario to happen. 
 - This can be disabled by setting it to any number above 21.

### dealDelay: number
- The amount of time (in seconds) between the dealer dealing cards. 0.3985 is default. <br />

### defaultBet: number
- The amount of money a player bets by default. 10 is default. <br />

### minBet: number
- The minimum amount of money a player can bet. 1 is default. <br />

### maxBet: number
- The maximum amount of money a player can bet. 100 is default. <br />

### bettingTime: number
- The amount of time (in seconds) a player has to bet. 20 is default. <br />

### initialPlayers: {Players}
- The player(s) that will be in the game initially.<br />

## Additional Object properties

### set: {} 
The set of all cards that will be used to deal.<br />

### playerCards: {}
A Dictionary of player names that holds the cards they have for any playing hands they currently have.<br />

### dealerCards: {}
A one-dimensional array of all cards in the dealer's hands.

### bets: {}
A dictionary of player names that stores the bet placed on the game by each player.<br />

### cutPoint: number
The point at which the deck is shuffled once enough cards are drawn. Calculated with the following formula: <br />
` math.floor(#self.set * maxPenetrationPercent)`

### betEnd: number
The unix time when betting will end. <br />

### debugEnabled: boolean
Used to enable/disable debug output. <br />

### event: BindableEvent
The event that the backend will fire to when game events happen. <br />


## Methods 

### blackjack:JoinTable(player: Player, position: number, money: number)
Joins a player to the table and will consider them for further games. Takes 3 positional arguments: <br />
`player: Player` - The player instance of the player to join the table. <br />
`position: number` - The player's physical position on the table (Used for turn order). <br />
`money: number` - The player's money/points available for them to bet. (This should be tracked using datastores externally, however it is also stored locally.) <br />


### blackjack:LeaveTable(playerName: string)
Removes a player from the table and will not consider them for further bets. <br />
- If a player leaves mid-game, their hand will still be played but they will automatically stand, with their game results still being returned. <br />


### blackjack:Round()
Starts a round of blackjack. Returns the results of each player's hand at the end of the round. <br />


### blackjack:TakeBets()
Allows players to make bets for the next game. Fires a remote to the client of each player to begin the betting phase. <br />
- Will wait for every player to make a bet, or will timeout after the specified `bettingTime` has passed. <br />

### blackjack:Deal() 
Deals two cards to all players currently on the table, as well as the dealer. <br />


### blackjack:DealCard(player: Player, handNumber: string)
Deal a single card to a specified player in the specified hand they are playing and returns it. Takes 2 required positional arguments: <br />
`player: Player` - The player instance of the player to deal a card to. <br />
  - "`Dealer`" can be passed as the `player` argument to deal a card to the dealer. <br /><br />
  `handNumber: string` - The hand to deal a card to. (`"Hand1"` or `"Hand2"`) <br />


### blackjack:Shuffle(shuffleAmount: number)
Shuffle the game's card set in-place. Takes 1 optional positional argument: <br />
`shuffleAmount: number` - The number of times the shuffle algorithm will be applied to the set. This defaults to 1 if unspecified. <br />


### blackjack:CreateSet(deckAmount: number)
Creates a set of cards using a specified amount of decks. Takes 1 positional argument: <br />
`deckAmount: number` - The amount of decks to use in the set. Defaults to 4.<br />

### blackjack:DealerPlay()
Continually draws cards for the dealer until handTotal>=17 (hard), or skips this if each player has blackjack or is bust.<br />


### blackjack:HandlePlayerAction(player: Player, playingHand: string)
Handles a player's turn - including all actions they can take - and awaits their choice until timeout, or until they can no longer act. Takes two positional arguments:<br />
`player: Player` - The player taking their turn. <br />
`playingHand: string` - The hand the player is playing. <br />


### blackjack.getHandTotal(hand)
Returns the total value of a given hand. Accounts for soft hands if a player has an ACE and goes above 21.<br />


### blackjack.getCardValue(card)
Gets the value of a given card. Will always return 11 for ACE.<br />













