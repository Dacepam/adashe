@IsTest
private class MembershipTriggerTest {

    private static User createTestUser(String prefix) {
        Profile profileRecord = [
            SELECT Id FROM Profile WHERE Name = 'Standard User' LIMIT 1
        ];

        String uniqueValue = prefix + '.' + System.now().getTime()
            + '.' + Crypto.getRandomInteger() + '@adashe.test';

        User newUser = new User(
            Alias = 'memtest',
            Email = uniqueValue,
            EmailEncodingKey = 'UTF-8',
            LastName = prefix,
            LanguageLocaleKey = 'en_US',
            LocaleSidKey = 'en_US',
            TimeZoneSidKey = 'Africa/Lagos',
            ProfileId = profileRecord.Id,
            Username = uniqueValue
        );
        insert newUser;
        return newUser;
    }

    private static Savings_Group__c createGroup(String name) {
        Savings_Group__c groupRecord = new Savings_Group__c(
            Name = name,
            Group_Type__c = 'Fixed Savings',
            Status__c = 'Active',
            Contribution_Amount__c = 5000,
            Frequency__c = 'Monthly'
        );
        insert groupRecord;
        return groupRecord;
    }

    private static Boolean hasMembershipShare(Id groupId, Id userId) {
        return [
            SELECT COUNT()
            FROM Savings_Group__Share
            WHERE ParentId = :groupId
              AND UserOrGroupId = :userId
              AND RowCause = 'Group_Membership_Access__c'
        ] > 0;
    }

    @IsTest
    static void handlesMembershipLifecycleAndReassignment() {
        User firstUser = createTestUser('trigger.first');

        Member__c firstMember = new Member__c(
            Name = 'First Trigger Member',
            User__c = firstUser.Id
        );
        insert firstMember;

        Savings_Group__c firstGroup = createGroup('Trigger First Group');

        Membership__c membership = new Membership__c(
            Member__c = firstMember.Id,
            Savings_Group__c = firstGroup.Id,
            Status__c = 'Active',
            Join_Date__c = Date.today()
        );
        insert membership;

        System.assert(
            hasMembershipShare(firstGroup.Id, firstUser.Id),
            'Insert should create the member share.'
        );

        // An unrelated field update should preserve the existing share.
        membership.Join_Date__c = Date.today().addDays(1);
        update membership;

        System.assert(
            hasMembershipShare(firstGroup.Id, firstUser.Id),
            'An unrelated update should preserve the existing share.'
        );

        // Delete should revoke the membership-based share.
        delete membership;

        System.assertEquals(
            false,
            hasMembershipShare(firstGroup.Id, firstUser.Id),
            'Delete should revoke the membership-based share.'
        );

        // Undelete should restore access for the active membership.
        undelete membership;

        System.assert(
            hasMembershipShare(firstGroup.Id, firstUser.Id),
            'Undelete should restore the share for the active membership.'
        );
    }

    @IsTest
    static void statusChangeRevokesAndRestoresAccess() {
        User memberUser = createTestUser('trigger.status');

        Member__c member = new Member__c(
            Name = 'Status Trigger Member',
            User__c = memberUser.Id
        );
        insert member;

        Savings_Group__c groupRecord = createGroup('Status Trigger Group');

        Membership__c membership = new Membership__c(
            Member__c = member.Id,
            Savings_Group__c = groupRecord.Id,
            Status__c = 'Active',
            Join_Date__c = Date.today()
        );
        insert membership;

        System.assert(hasMembershipShare(groupRecord.Id, memberUser.Id));

        membership.Status__c = 'Left';
        update membership;

        System.assertEquals(
            false,
            hasMembershipShare(groupRecord.Id, memberUser.Id)
        );

        membership.Status__c = 'Active';
        update membership;

        System.assert(hasMembershipShare(groupRecord.Id, memberUser.Id));
    }
}
