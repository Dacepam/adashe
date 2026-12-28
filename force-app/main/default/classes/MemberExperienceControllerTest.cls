@IsTest
private class MemberExperienceControllerTest {
    @TestSetup
    static void setupData() {
        User currentUser = [SELECT Id FROM User WHERE Id = :UserInfo.getUserId()];
        List<PermissionSet> grants = [
            SELECT Id FROM PermissionSet
            WHERE Name IN ('Adashe_Portal_Dashboard', 'Adashe_Member')
        ];
        List<PermissionSetAssignment> assignments = new List<PermissionSetAssignment>();
        for (PermissionSet grant : grants) {
            assignments.add(new PermissionSetAssignment(AssigneeId = currentUser.Id, PermissionSetId = grant.Id));
        }
        if (!assignments.isEmpty()) insert assignments;

        System.runAs(currentUser) {
        Savings_Group__c groupRecord = new Savings_Group__c(
            Name = 'Member Experience Group',
            Description__c = 'A group used to verify the member portal.',
            Group_Type__c = 'Fixed Savings',
            Status__c = 'Active',
            Contribution_Amount__c = 2500,
            Frequency__c = 'Monthly',
            Admin__c = currentUser.Id,
            Platform_Administrator__c = currentUser.Id
        );
        insert groupRecord;
        Savings_Cycle__c cycle = new Savings_Cycle__c(
            Name = 'Member Experience Cycle',
            Savings_Group__c = groupRecord.Id,
            Start_Date__c = Date.today(),
            End_Date__c = Date.today().addMonths(3),
            Interest_Period_End__c = Date.today(),
            Interest_Rate__c = 10,
            Interest_Type__c = 'Simple',
            Status__c = 'Active',
            Contribution_Amount_Snapshot__c = 2500,
            Contribution_Frequency_Snapshot__c = 'Monthly'
        );
        insert cycle;
        Member__c memberRecord = new Member__c(
            Name = 'Member Experience Test',
            User__c = currentUser.Id,
            Email__c = 'before@example.test',
            Phone__c = '08000000000'
        );
        insert memberRecord;
        insert new Membership__c(
            Member__c = memberRecord.Id,
            Savings_Group__c = groupRecord.Id,
            Status__c = 'Active',
            Join_Date__c = Date.today()
        );
        Savings_Group__c unrelatedGroup = new Savings_Group__c(
            Name = 'Unrelated Member Group',
            Group_Type__c = 'Fixed Savings',
            Status__c = 'Active',
            Contribution_Amount__c = 9000,
            Frequency__c = 'Weekly',
            Admin__c = currentUser.Id,
            Platform_Administrator__c = currentUser.Id
        );
        insert unrelatedGroup;
        Member__c unrelatedMember = new Member__c(Name = 'Unrelated Member');
        insert unrelatedMember;
        insert new Membership__c(
            Member__c = unrelatedMember.Id,
            Savings_Group__c = unrelatedGroup.Id,
            Status__c = 'Active',
            Join_Date__c = Date.today()
        );
        }
    }

    @IsTest
    static void groupsReturnOnlyTheCurrentMembersMembershipsAndCycleTerms() {
        Test.startTest();
        List<MemberExperienceController.GroupRow> rows = MemberExperienceController.getMyGroups();
        Test.stopTest();
        System.assertEquals(1, rows.size());
        System.assertEquals('Member Experience Group', rows[0].groupName);
        System.assertEquals('A group used to verify the member portal.', rows[0].groupDescription);
        System.assertEquals('Active', rows[0].membershipStatus);
        System.assertEquals('Member Experience Cycle', rows[0].activeCycleName);
        System.assertEquals(2500, rows[0].cycleContributionAmount);
        System.assertEquals('Monthly', rows[0].cycleFrequency);
    }

    @IsTest
    static void profileCanReadAndUpdateOnlyItsLinkedMemberContactFields() {
        MemberExperienceController.MemberProfile beforeUpdate = MemberExperienceController.getMyProfile();
        System.assertEquals('Member Experience Test', beforeUpdate.name);
        System.assertEquals('before@example.test', beforeUpdate.email);

        Test.startTest();
        MemberExperienceController.MemberProfile updated =
            MemberExperienceController.updateMyProfile('member.updated@example.test', '08012345678');
        Test.stopTest();

        System.assertEquals(beforeUpdate.memberId, updated.memberId);
        System.assertEquals('Member Experience Test', updated.name);
        System.assertEquals('member.updated@example.test', updated.email);
        System.assertEquals('08012345678', updated.phone);
        System.assertEquals(1, [
            SELECT COUNT() FROM Member__c
            WHERE User__c = :UserInfo.getUserId()
              AND Email__c = 'member.updated@example.test'
              AND Phone__c = '08012345678'
        ]);
    }
}