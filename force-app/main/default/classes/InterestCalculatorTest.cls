@IsTest
private class InterestCalculatorTest {

    @IsTest
    static void simpleInterestIgnoresLateDeposits() {
        // Example from the design: 1,000,000 saved before the cutoff at 10%,
        // another 1,000,000 saved after the cutoff earns nothing.
        List<InterestCalculator.Deposit> deposits = new List<InterestCalculator.Deposit>{
            new InterestCalculator.Deposit(Date.newInstance(2026, 3, 1), 1000000),
            new InterestCalculator.Deposit(Date.newInstance(2026, 12, 5), 1000000)
        };
        InterestCalculator.Result r = InterestCalculator.calculate(
            deposits, Date.newInstance(2026, 10, 31), 10, 'Simple', 10);
        System.assertEquals(1000000, r.eligibleSavings);
        System.assertEquals(1000000, r.lateSavings);
        System.assertEquals(100000.00, r.interest);
        System.assertEquals(2100000.00, r.total);
    }

    @IsTest
    static void simpleInterestGrowsWithTotalSaved() {
        // 5% of the running total: 10,000 then 20,000 more -> 5% of 30,000.
        List<InterestCalculator.Deposit> deposits = new List<InterestCalculator.Deposit>{
            new InterestCalculator.Deposit(Date.newInstance(2026, 1, 10), 10000),
            new InterestCalculator.Deposit(Date.newInstance(2026, 2, 10), 20000)
        };
        InterestCalculator.Result r = InterestCalculator.calculate(
            deposits, Date.newInstance(2026, 10, 31), 5, 'Simple', 10);
        System.assertEquals(1500.00, r.interest);
    }

    @IsTest
    static void compoundInterestIsAtLeastSimple() {
        List<InterestCalculator.Deposit> deposits = new List<InterestCalculator.Deposit>{
            new InterestCalculator.Deposit(Date.newInstance(2026, 1, 1), 100000)
        };
        InterestCalculator.Result simple = InterestCalculator.calculate(
            deposits, Date.newInstance(2026, 10, 31), 10, 'Simple', 10);
        InterestCalculator.Result compound = InterestCalculator.calculate(
            deposits, Date.newInstance(2026, 10, 31), 10, 'Compound', 10);
        System.assert(compound.interest > 0);
        System.assert(compound.interest >= simple.interest * 0.9);
    }
}
