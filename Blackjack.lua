local replicatedStorage = game:GetService("ReplicatedStorage")
local serverStorage = game:GetService("ServerStorage")
local playerService = game:GetService("Players")

local actionRemote = replicatedStorage.Action or Instance.new("UnreliableRemoteEvent", replicatedStorage)
local betRemote = replicatedStorage.Bet or Instance.new("UnreliableRemoteEvent", replicatedStorage)

actionRemote.Name = "Action"
betRemote.Name = "Bet"

-- These can be changed to add more suits or values, or simply change the default values
-- It should be noted that an increase in suits/values will mean a larger deck size
local SUITS = {
	"Spades",
	"Clubs",
	"Diamonds",
	"Hearts"
}

local VALUES = {
	"2",
	"3",
	"4",
	"5",
	"6",
	"7",
	"8",
	"9",
	"10",
	"Jack",
	"Queen",
	"King",
	"Ace"
}

local SPECIAL_VALUES = {
	["Jack"] = 10,
	["Queen"] = 10,
	["King"] = 10,
	["Ace"] = 11
}

local blackjack = {}
blackjack.__index = blackjack

local function getDictLength(dict)
	local i = 0
	for _,_ in dict do 
		i += 1
	end
	return i
end

function blackjack.getCardValue(card)
	local cardValue = card["Value"]
	local value = tonumber(cardValue) or SPECIAL_VALUES[cardValue]
	return value
end

function blackjack.getHandTotal(hand)
	local total = 0
	for _,card in hand do 
		if type(card) == "table" then
			total += blackjack.getCardValue(card)
		end
	end
	if total > 21 then
		for _,card in hand do 
			if type(card) == "table" then
				if card["Value"] == "Ace" then
					total -= 10
				end
			end
		end
	end
	return total
end

function blackjack:HandlePlayerAction(player: Player, playingHand: string	)
	local startTimer = tick()
	local playerName = player.Name
	local playerCards = self.playerCards[playerName]
	local hand = playerCards[playingHand]
	if #hand < 2 then return end
	
	local card1 = hand[1]
	local card2 = hand[2]
	local initialTotal = blackjack.getCardValue(card1) + blackjack.getCardValue(card2)

	if initialTotal == 21 then
		if self.debugEnabled then
			print(`{self.tableName}: {player.Name} has Blackjack!`)
		end
		table.insert(hand, "Blackjack")
		return true
	end

	local actions = {
		"Hit",
		"Stand",
		"Double"
	}

	if blackjack.getCardValue(card1) == blackjack.getCardValue(card2) and #playerCards["Hand2"] == 0 then
		table.insert(actions,"Split")
	end
	
	local connection
	connection = actionRemote.OnServerEvent:Connect(function(plr, action)
		if plr ~= player then return end
		if not self.players[plr.Name] then
			actionRemote:FireClient(plr, playingHand, "Stand")
			connection:Disconnect()
		end
		startTimer = tick()
		local hand1 = playerCards["Hand1"]
		local hand2 = playerCards["Hand2"]
		
		if action == "Hit" then
			self:DealCard(player, playingHand)
		elseif action == "Double" then
			self:DealCard(player, playingHand)
			table.insert(hand, "Double")
			actions = {}
			connection:Disconnect()
		elseif action == "Stand" then
			table.insert(hand, "Stand")
			actions = {}
			connection:Disconnect()
		elseif action == "Split" then
			self.event:Fire(plr.Name,action, playerCards["Hand1"])
			local removedCard = table.remove(playerCards["Hand1"], 1)
			table.insert(playerCards["Hand2"], removedCard)
			self:DealCard(player, "Hand2")
			self:DealCard(player, "Hand1")
		end
		
		actions = (action == "Split" and {"Hit", "Stand", "Double"}) or {"Hit", "Stand"}
		
		if #actions > 0 then
			local handTotal = blackjack.getHandTotal(hand)
			if handTotal == 21 and #hand < self.autoWinAmount then
				table.insert(hand, "Stand")
				actions = {}
					actionRemote:FireClient(player, playingHand, "Stand")
				connection:Disconnect()
			elseif handTotal > 21 then
				table.insert(hand, "Bust")
				actions = {}
				actionRemote:FireClient(player, playingHand, "Bust")
				connection:Disconnect()
			elseif handTotal <= 21 and #hand >= self.autoWinAmount then
				table.insert(hand, "Stand")
				actions = {}
				actionRemote:FireClient(player, playingHand, "Stand")
				connection:Disconnect()
			end
		end
		
		if connection.Connected then
			actionRemote:FireClient(player, playingHand, actions)
		end
		if self.debugEnabled then
			print(`{self.tableName}: {player.Name}'s current hand value: {blackjack.getHandTotal(hand)}`)
		end
	end)
	
	task.wait(self.dealDelay)
	actionRemote:FireClient(player, playingHand, actions)
	
	startTimer = tick()
	repeat task.wait() until not connection.Connected or tick() - startTimer >= self.maxPlayTime or not playerService:FindFirstChild(player.Name) or not self.players[player.Name]
	
	if tick() - startTimer >= self.maxPlayTime and playerService:FindFirstChild(player.Name) then
		if self.debugEnabled then
			print(`{self.tableName}: {player.Name} is taking too long. Standing their hand.`)
		end
		connection:Disconnect()
		actionRemote:FireClient(player, playingHand, "Stand")
		return "Stand"
	elseif not playerService:FindFirstChild(player.Name) then
		connection:Disconnect()
		self:LeaveTable(player.Name)
		return "Stand"
	end
end

function blackjack:DealerPlay()
	local allBust = true
	for playerName, playerHands in self.playerCards do 
		for hand,cards in playerHands do 
			if #cards > 0 and cards[#cards] ~= "Bust" and cards[#cards] ~= "Blackjack" then
				allBust = false
				break
			end
		end
	end
	local handTotal = blackjack.getHandTotal(self.dealerCards)
	
	if allBust then
		return handTotal
	end
	
	while handTotal < 17 and not allBust do 
		-- task.wait(self.dealDelay) --[[Possible duplicate line]]--
		self:DealCard("Dealer")
		handTotal = blackjack.getHandTotal(self.dealerCards)
		if self.dealDelay == 0 then
			task.wait()
		end
	end
	return handTotal
end

function blackjack:CreateSet(deckAmount: number)
	local deckAmount = deckAmount or 4
	for _ = 1, deckAmount do
		for _,suit in SUITS do
			for _,value in VALUES do
				table.insert(self.set, {["Suit"] = suit, ["Value"] = value})
			end
		end
	end
	
	self:Shuffle(4)
end

function blackjack:Shuffle(shuffleAmount: number)
	if self.debugEnabled then
		print(`{self.tableName}: Shuffling set...`)
	end
	shuffleAmount = shuffleAmount or 1
	for _ = 1, shuffleAmount do
		for i = 1, #self.set do
			local j = math.random(1, #self.set)
			self.set[i], self.set[j] = self.set[j], self.set[i]
		end
	end
	self.totalCardsDealt = 0
end

function blackjack:DealCard(player: Player, handNumber: string)
	local card = table.remove(self.set, 1)
	if player == "Dealer" then
		table.insert(self.dealerCards, card)
		self.event:Fire("Dealer", "Card", card, 1, self.dealerCards)
	else
		local playerName = player.Name
		local hand = handNumber
		
		if not self.playerCards[playerName] then
			self.playerCards[playerName] = {}
			self.playerCards[playerName]["Hand1"] = {}
			self.playerCards[playerName]["Hand2"] = {}
		end
		
		local playerCards = self.playerCards[playerName]
		table.insert(playerCards[hand], card)
		
		if self.debugEnabled then
			print(`{self.tableName}: Card dealt to {player}: {card["Value"]} of {card["Suit"]}`)
		end
		
		self.event:Fire(playerName, "Card", card, handNumber, playerCards)
	end
	
	if self.dealDelay > 0 then
		task.wait(self.dealDelay)
	end
	
	table.insert(self.set, card)
	self.totalCardsDealt += 1
	
	return card
end

function blackjack:Deal()
	for _ = 1,2 do 
		self:DealCard("Dealer")
	end
	for playerName, playerInfo in self.players do
		for __ = 1, 2 do
			local player = playerService:FindFirstChild(playerName)
			if player and self.bets[playerName] then
				self:DealCard(player, "Hand1")
			end
		end
	end
end

function blackjack:TakeBets()
	local playerBetsRecieved = 0
	self.betEnd = tick() + self.bettingTime
	
	for playerName, playerData in self.players do
		local player = playerService:FindFirstChild(playerName)
		if player then
			betRemote:FireClient(player, self.defaultBet, self.minBet, self.maxBet, self.betEnd, playerData["Money"])
			self.bets[playerName] = self.defaultBet
		end
	end
	
	repeat task.wait() until tick() >= self.betEnd
	
	local connection
	connection = betRemote.OnServerEvent:Connect(function(player, betText)
		if self.players[player.Name] then
			local betAmount = tonumber(betText) or self.defaultBet
			betAmount = math.round(math.clamp(betAmount, self.minBet, self.maxBet))
			self.bets[player.Name] = betAmount
			playerBetsRecieved += 1
		end
	end)
	
	for playerName, _ in self.players do
		local player = playerService:FindFirstChild(playerName)
		if player then
			betRemote:FireClient(player)
		else
			self:LeaveTable(playerName)
			self.bets[playerName] = nil
		end
	end
	
	local timeout = tick() + 5
	repeat task.wait() until playerBetsRecieved == getDictLength(self.players) or tick() >= timeout
	connection:Disconnect()
end

function blackjack:Round()
	if (next(self.players) == nil) then return end
	
	self:TakeBets()
	
	if self.totalCardsDealt >= self.cutPoint then
		self:Shuffle(4)
	end
	
	if (next(self.players) == nil) then return end
	
	self:Deal()
	
	local results = {}
	local revealedCard = self.dealerCards[2]
	local hiddenCard = self.dealerCards[1]
	local dealerInitialTotal = blackjack.getHandTotal(self.dealerCards)
	
	--[[
	if revealedCard["Value"] == "Ace" then
		print(`Dealer has an {revealedCard["Value"]} of {revealedCard["Suit"]}`)
	else
		print(`Dealer has a {revealedCard["Value"]} of {revealedCard["Suit"]}`)
	end
	--]]
	
	if dealerInitialTotal == 21 then
		if self.debugEnabled then
			print(`{self.tableName}: Dealer has blackjack!`)
		end
		
		for playerName, playerInfo in self.players do 
			results[playerName] = {}
			if blackjack.getHandTotal(self.playerCards[playerName]["Hand1"]) == 21 then
				results[playerName]["Hand1"] = "Push"
			else
				results[playerName]["Hand1"] = "Lose"
			end
		end
	else
		local function playerTurn(playerName)
			if self.players[playerName] and self.bets[playerName] then
				if self.debugEnabled then
					print(`{self.tableName}: {playerName}'s turn.`)
				end

				local player = playerService:FindFirstChild(playerName)
				if player then
					local autoStand = self:HandlePlayerAction(player, "Hand1")
					if not autoStand then
						self:HandlePlayerAction(player, "Hand2")
					end
				end
			end
		end
		local turnOrder = 1
		local plays = 0
		local playerAmount = getDictLength(self.players)
		while plays < playerAmount do 
			for playerName, playerInfo in self.players do
				if playerInfo["TablePos"] == turnOrder then
					playerTurn(playerName)
					plays += 1
					break
				end
			end
			turnOrder += 1
			task.wait() -- not required but its going here so im not responsible for a crash
		end
		
		local dealerTotal = self:DealerPlay()
		
		for playerName,cards in self.playerCards do 
			results[playerName] = {}
			
			local cards = self.playerCards[playerName]
			for handNum,hand in cards do 
				if #hand > 0  then
					results[playerName][handNum] = {
						["Result"] = "",
						["Double"] = false
					}
					
					local handEnd = table.remove(hand, #hand)
					local handTotal = blackjack.getHandTotal(hand)
					
					if handEnd == "Double" then
						results[playerName][handNum]["Double"] = true
					end

					if handEnd == "Bust" or handTotal > 21 then
						results[playerName][handNum]["Result"] = "Lose"
					elseif handTotal == 21 and handEnd == "Blackjack" then
						results[playerName][handNum]["Result"] = "Blackjack"
					elseif handEnd == "Stand" or handEnd == "Double" then
						if #hand == 2 and handTotal == 21 then
							results[playerName][handNum]["Result"] = "Blackjack"
						elseif (dealerTotal > 21 or handTotal > dealerTotal) or #hand == self.autoWinAmount then
							results[playerName][handNum]["Result"] = "Win"
						elseif dealerTotal == handTotal then
							results[playerName][handNum]["Result"] = "Push"
						else
							results[playerName][handNum]["Result"] = "Lose"
						end
					end
				end
			end
		end
	end
	
	self.event:Fire(nil, "RoundEnd", results, self.dealerCards)
	
	self.playerCards = {}
	self.dealerCards = {}
	self.playerBets = {}
	
	return results
end

function blackjack:JoinTable(player: Player, position: number, money: number)
	self.players[player.Name] = {["TablePos"] = position, ["Money"] = money}
	if self.betEnd > tick() then
		betRemote:FireClient(player, self.defaultBet, self.minBet, self.maxBet, self.betEnd, money)
	end
end

function blackjack:LeaveTable(playerName: string)
	self.players[playerName] = nil
	
	if self.playerCards[playerName] then
		table.insert(self.playerCards[playerName]["Hand1"], "Bust")
		table.insert(self.playerCards[playerName]["Hand2"], "Bust")
	else
		self.bets[playerName] = nil
	end
end


--[[
tableName: string - The name of the table. 

deckAmount: number - The amount of decks to use in a set. 4 is default, and is the minimum recommended.

maxPenetrationPercent: number - The percentage of the set that can be used before the set is shuffled. 0.6 is default. 
 # There is no recommended amount for this - a lower percentage means a much less predictable game and less card counting possibilities. 
 
maxPlayTime: number - The maximum amount of time (in seconds) a player has to decide on an action during their turn. 20 is default, with 10 being a recommended minimum. 

autoWinAmount: number - The amount of cards a player needs to pull to automatically win that hand, assuming their total is below 21.
 # 6 Is the default, however 7 can be used for a lower posbility of this happening. Anything above 7 is borderline impossible unless a larger deck amount is used.
 # It should also be noted that even at 6, this is still an extremely unlikely scenario to happen. 
 # This can be disabled by setting it to any number above 21.

dealDelay: number - The amount of time (in seconds) between the dealer dealing cards. 0.3985 is default. 

defaultBet: number - The amount of money a player bets by default. 10 is default. 

minBet: number - The minimum amount of money a player can bet. 1 is default. 

maxBet: number - The maximum amount of money a player can bet. 100 is default. 

bettingTime: number - The amount of time (in seconds) a player has to bet. 20 is default. 

initialPlayers: {Players} - The player(s) that will be in the game initially. 
--]]

function blackjack.new(tableName: string, deckAmount: number, maxPenetrationPercent: number, maxPlayTime: number, autoWinAmount: number, dealDelay:number, defaultBet: number, minBet: number, maxBet: number, bettingTime: number, initialPlayers: {Players})
	maxPlayTime = maxPlayTime or 20
	maxPenetrationPercent = maxPenetrationPercent or 0.6
	deckAmount = math.floor(deckAmount) or 4
	dealDelay = dealDelay or 0.3985
	defaultBet = defaultBet or 10
	minBet = minBet or 1
	maxBet = maxBet or 100
	bettingTime = bettingTime or 20
	autoWinAmount = autoWinAmount or 6
	
	if not tableName then 
		warn("A table name is required.")
		return
	end
	
	if not tonumber(deckAmount) or deckAmount < 1 then
		warn("deckAmount must be an integer greater than 0.")
		return
	end
	
	if not tonumber(maxPenetrationPercent) or maxPenetrationPercent > 1 or maxPenetrationPercent < 0 then
		warn("maxPenetrationPercent must be a number between 0 and 1 (inclusive).")
		return
	end
	
	if not tonumber(maxPlayTime) then
		warn("maxPlayTime must be a number.")
		return
	end
	
	if not tonumber(defaultBet) or defaultBet > maxBet or defaultBet < minBet then
		warn("defaultBet must be a number between minBet and maxBet.")
		return
	end
	
	if not tonumber(minBet) or minBet > maxBet then
		warn("minBet must be a number less than or equal to maxBet.")
		return
	end
	
	if not tonumber(maxBet) then
		warn("maxBet must be a number greater than or equal to minBet.")
		return
	end
	
	if not tonumber(autoWinAmount) then
		warn("autoWinAmount not specified correctly, so it will be disabled.")
		autoWinAmount = 22
	end

	if not tonumber(dealDelay) then	
		warn("dealDelay not specified correctly, using default.")
		dealDelay = 0.3985
	end
	
	if maxPlayTime < 10 then
		warn("maxPlayTime time is recommended to be 10 seconds or above.")
	end
	
	if bettingTime < 10 then
		warn("bettingTime is recommended to be 10 seconds or above.")
	end
	
	print("Debug is enabled. Set debugEnabled to false to disable.")
	
	local players = {}
	local event = Instance.new("BindableEvent", serverStorage)
	for slot, player in initialPlayers do 
		players[player.Name] = {["TablePos"] = slot, ["Money"] = 100}
	end
	
	event.Name = tableName
	event.Parent = serverStorage
	
	local self = setmetatable({
		set = {},
		players = players,
		playerCards = {},
		dealerCards = {},
		bets = {},
		tableName = tableName,
		maxPlayTime = maxPlayTime,
		dealDelay = dealDelay,
		totalCardsDealt = 0,
		cutPoint = 0,
		minBet = minBet,
		maxBet = maxBet,
		defaultBet = defaultBet,
		bettingTime = bettingTime,
		autoWinAmount = autoWinAmount,
		betEnd = tick(),
		debugEnabled = true,
		event = event
	}, blackjack)
	
	self:CreateSet(deckAmount)
	self.cutPoint = math.floor(#self.set * maxPenetrationPercent)
	
	--[[ For testing purposes 
	--	guarantees a single player double blackjack
		self.set[3] = {["Suit"] = "Spades", ["Value"] = "Ace"}
		self.set[4] = {["Suit"] = "Spades", ["Value"] = "Ace"}
		self.set[5] = {["Suit"] = "Spades", ["Value"] = "King"}
		self.set[6] = {["Suit"] = "Spades", ["Value"] = "King"}
	--]]
	--[[ Pull 6 (or 7) cards and still be below 21
	--	Auto-win excluding dealer blackjack (which will end the game immediately anyway once all cards have been dealt)
		self.set[3] = {["Suit"] = "Spades", ["Value"] = "Ace"}
		self.set[4] = {["Suit"] = "Spades", ["Value"] = "Ace"}
		self.set[5] = {["Suit"] = "Spades", ["Value"] = "Ace"}
		self.set[6] = {["Suit"] = "Spades", ["Value"] = "Ace"}
		self.set[7] = {["Suit"] = "Spades", ["Value"] = "Ace"}
		self.set[8] = {["Suit"] = "Spades", ["Value"] = "Ace"}
		self.set[9] = {["Suit"] = "Spades", ["Value"] = "Ace"}
	--]]

	return self
end

return blackjack