@IsTest
private class CycleReportingServiceTest {
    @TestSetup
    static void setupData() {
        Savings_Group__c groupRecord = new Savings_Group__c(
            Name = 'Sprint 5 Reporting Group',
            Group_Type__c = 'Fixed Savings',
            Status__c = 'Active',
            Contribution_Amount__c = 1000,
            Frequency__c = 'Monthly',
            Admin__c = UserInfo.getUserId()
        );
        insert groupRecord;
        Savings_Cycle__c cycle = new Savings_Cycle__c(
            Name = 'Sprint 5 Reporting Cycle', Savings_Group__c = groupRecord.Id,
            Start_Date__c = Date.today().addMonths(-1), End_Date__c = Date.today().addDays(-1),
            Status__c = 'Active'
        );
        insert cycle;
        Member__c member = new Member__c(Name = 'Reporting Member');
        insert member;
        Membership__c membership = new Membership__c(
            Member__c = member.Id, Savings_Group__c = groupRecord.Id,
            Status__c = 'Active', Join_Date__c = Date.today().addMonths(-1)
        );
        insert membership;
        insert new List<Contribution__c>{
            new Contribution__c(Savings_Cycle__c = cycle.Id, Membership__c = membership.Id,
                Due_Date__c = Date.today().addDays(-5), Amount_Due__c = 1000,
                Amount_Paid__c = 1000, Paid_Date__c = Date.today().addDays(-4), Status__c = 'Paid'),
            new Contribution__c(Savings_Cycle__c = cycle.Id, Membership__c = membership.Id,
                Due_Date__c = Date.today().addDays(-2), Amount_Due__c = 500, Status__c = 'Pending')
        };
    }

    @IsTest
    static void returnsCycleFinancialTotalsForGroupAdmin() {
        Id cycleId = [SELECT Id FROM Savings_Cycle__c WHERE Name = 'Sprint 5 Reporting Cycle' LIMIT 1].Id;
        Test.startTest();
        CycleReportingService.CycleSummary summary = CycleReportingService.getCycleSummary(cycleId);
        Test.stopTest();
        System.assertEquals(cycleId, summary.cycleId);
        System.assertEquals(2, summary.contributionCount);
        System.assertEquals(1000, summary.contributionsPaid);
        System.assertEquals(500, summary.contributionsOutstanding);
        System.assertEquals(0, summary.payoutCount);
        System.assertEquals(0, summary.payoutsPaid);
    }

    @IsTest
    static void rejectsNullCycleId() {
        Boolean rejected = false;
        try {
            CycleReportingService.getCycleSummary(null);
        } catch (AuraHandledException e) {
            rejected = true;
        }
        System.assert(rejected);
    }
}