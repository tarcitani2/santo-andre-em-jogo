use crate::{Game, GameCommand, Phase};

impl Game {
    /// Next move for the absent player whose turn it is.
    ///
    /// Conservative by design: moves, pays, discards and passes. It never buys, trades or
    /// answers offers. It gives up on a debt only when `may_give_up` is set.
    #[must_use]
    pub fn autopilot(&self, may_give_up: bool) -> Option<GameCommand> {
        match self.phase() {
            _ if self.is_under_attack() => None,
            Phase::AwaitingRoll | Phase::AwaitingFare { .. } if self.window_is_open() => None,
            Phase::AwaitingRoll | Phase::AwaitingFare { .. } => Some(GameCommand::RollDice),
            Phase::AwaitingPurchase { .. } => Some(GameCommand::DeclinePurchase),
            Phase::AwaitingEndTurn => Some(GameCommand::EndTurn),
            Phase::AwaitingDiscard => {
                let card = self.cards_of(self.turn()).first()?.id;
                Some(GameCommand::DiscardCard { card })
            }
            Phase::AwaitingPayment { debt } if self.balance(self.turn()) >= debt.amount => {
                Some(GameCommand::PayDebt)
            }
            Phase::AwaitingPayment { .. } if may_give_up => Some(GameCommand::DeclareBankruptcy),
            Phase::AwaitingPayment { .. } | Phase::Finished { .. } => None,
        }
    }
}
