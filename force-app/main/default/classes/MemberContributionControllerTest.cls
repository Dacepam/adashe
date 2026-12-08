@IsTest
private class MemberContributionControllerTest {
    @TestSetup
    static void setupData() {
        Savings_Group__c grp = new Savings_Group__c(
            Name = 'Member View Group',
            Group_Type__c = 'Fixed Savings',
            Status__c = 'Active',
            Contribution_Amount__c = 3000,
            Frequency__c = 'Monthly'
        );
        insert grp;

        Savings_Cycle__c cycle = new Savings_Cycle__c(
            Name = 'Member View Cycle',
            Savings_Group__c = grp.Id,
            Start_Date__c = Date.today(),
            End_Date__c = Date.today().addMonths(2)
        );
        insert cycle;

        Member__c memberRecord = new Member__c(
            Name = 'Authenticated Member',
            User__c = UserInfo.getUserId()
        );
        insert memberRecord;

        Membership__c membership = new Membership__c(
            Member__c = memberRecord.Id,
            Savings_Group__c = grp.Id,
            Status__c = 'Active',
            Join_Date__c = Date.today()
        );
        insert membership;

        insert new Contribution__c(
            Savings_Cycle__c = cycle.Id,
            Membership__c = membership.Id,
            Due_Date__c = Date.today(),
            Amount_Due__c = 3000,
            Amount_Paid__c = 0,
            Status__c = 'Pending',
            Interest_Eligible__c = false
        );
    }

    @IsTest
    static void returnsAuthenticatedMembersContributions() {
        Test.startTest();
        List<MemberContributionController.ContributionRow> rows =
            MemberContributionController.getMyContributions();
        Test.stopTest();

        System.assertEquals(1, rows.size());
        System.assertEquals('Pending', rows[0].status);
        System.assertEquals(3000, rows[0].amountDue);
    }
}
