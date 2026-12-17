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

        // Same group and cycle, but not linked to the authenticated user.
        Member__c anotherMember = new Member__c(Name = 'Another Group Member');
        insert anotherMember;

        Membership__c anotherMembership = new Membership__c(
            Member__c = anotherMember.Id,
            Savings_Group__c = grp.Id,
            Status__c = 'Active',
            Join_Date__c = Date.today()
        );
        insert anotherMembership;

        insert new Contribution__c(
            Savings_Cycle__c = cycle.Id,
            Membership__c = anotherMembership.Id,
            Due_Date__c = Date.today(),
            Amount_Due__c = 9000,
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
        System.assertEquals(1, rows.size(), 'A member must not see another member contribution in the same group.');
    }

    @IsTest
    static void duplicateMemberUserLinkFailsWithoutReturningOtherContributions() {
        Member__c duplicateLink = new Member__c(
            Name = 'Duplicate Authenticated Member',
            User__c = UserInfo.getUserId()
        );
        Database.SaveResult result = Database.insert(duplicateLink, false);
        System.assertEquals(false, result.isSuccess(), 'Duplicate user links must be rejected.');

        List<MemberContributionController.ContributionRow> rows =
            MemberContributionController.getMyContributions();
        System.assertEquals(1, rows.size(), 'A rejected duplicate link must not broaden contribution results.');
        System.assertEquals(3000, rows[0].amountDue);
    }
}
