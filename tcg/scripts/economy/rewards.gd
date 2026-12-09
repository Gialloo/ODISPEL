class_name Rewards
extends RefCounted
## Crediti di fine partita (data/rewards/rewards.json). result: "win", "loss", "draw".

static func for_result(result: String, difficulty: String) -> int:
	CardDB.load_all()
	return int(CardDB.rewards.get(result, {}).get(difficulty, 0))


static func first_win_bonus(difficulty: String) -> int:
	CardDB.load_all()
	return int(CardDB.rewards.get("first_win_bonus", {}).get(difficulty, 0))


static func starting_credits() -> int:
	CardDB.load_all()
	return int(CardDB.rewards.get("starting_credits", 500))
