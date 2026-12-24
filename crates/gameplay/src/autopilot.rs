use crate::{Game, GameCommand, Phase};

impl Game {
    /// Next move for the absent player whose turn it is.
    ///
    /// Conservative by design: moves, pays and passes. It never buys, trades or
    /// answers offers. It gives up on a debt only when `may_give_up` is set.
    #[must_use]
    pub fn autopilot(&self, may_give_up: bool) -> Option<GameCommand> {
        match self.phase() {
            Phase::AwaitingRoll if self.window_is_open() => None,
            Phase::AwaitingRoll => Some(GameCommand::RollDice),
            Phase::AwaitingPurchase { .. } => Some(GameCommand::DeclinePurchase),
            Phase::AwaitingEndTurn => Some(GameCommand::EndTurn),
            Phase::AwaitingPayment { debt } if self.balance(self.turn()) >= debt.amount => {
                Some(GameCommand::PayDebt)
            }
            Phase::AwaitingPayment { .. } if may_give_up => Some(GameCommand::DeclareBankruptcy),
            Phase::AwaitingPayment { .. } | Phase::Finished { .. } => None,
        }
    }
}
