/**
 * Pure interest calculator for savings cycles. No DML, no SOQL.
 * Only deposits made on or before the interest period end are interest-eligible.
 *
 * Simple:   interest = eligible savings x rate
 * Compound: each eligible deposit grows at (rate / interestPeriodMonths) per month
 *           for the whole months remaining until the interest period end.
 * See docs/interest-rules.md for the assumptions.
 */
public with sharing class InterestCalculator {

    public class Deposit {
        public Date depositDate;
        public Decimal amount;
        public Deposit(Date depositDate, Decimal amount) {
            this.depositDate = depositDate;
            this.amount = amount;
        }
    }

    public class Result {
        public Decimal eligibleSavings = 0;
        public Decimal lateSavings = 0;
        public Decimal interest = 0;
        public Decimal total = 0;
    }

    public static Result calculate(
        List<Deposit> deposits,
        Date interestPeriodEnd,
        Decimal ratePercent,
        String interestType,
        Integer interestPeriodMonths
    ) {
        Result r = new Result();
        Decimal rate = ratePercent / 100;
        Boolean isCompound = interestType == 'Compound';
        Integer months = (interestPeriodMonths == null || interestPeriodMonths < 1) ? 1 : interestPeriodMonths;

        for (Deposit d : deposits) {
            if (d.depositDate <= interestPeriodEnd) {
                r.eligibleSavings += d.amount;
                if (isCompound) {
                    Integer remaining = d.depositDate.monthsBetween(interestPeriodEnd);
                    Double factor = Math.pow(1 + (Double) (rate / months), remaining);
                    r.interest += d.amount * (Decimal.valueOf(factor) - 1);
                }
            } else {
                r.lateSavings += d.amount;
            }
        }
        if (!isCompound) {
            r.interest = r.eligibleSavings * rate;
        }
        r.interest = r.interest.setScale(2);
        r.total = r.eligibleSavings + r.lateSavings + r.interest;
        return r;
    }
}
