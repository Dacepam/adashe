@IsTest
private class PlatformAdministratorSharingServiceTest {
    private static User makeUser(String suffix) {
        Profile profileRecord = [
            SELECT Id FROM Profile WHERE UserType = 'Standard' LIMIT 1
        ];
        String token = suffix + '.' + System.now().getTime() + '.' +
            Crypto.getRandomInteger() + '@adashe.test';
        User userRecord = new User(
            Alias = suffix.left(8),
            Email = token,
            EmailEncodingKey = 'UTF-8',
            LastName = suffix,
            LanguageLocaleKey = 'en_US',
            LocaleSidKey = 'en_US',
            TimeZoneSidKey = 'Africa/Lagos',
            ProfileId = profileRecord.Id,
            Username = token
        );
        insert userRecord;
        return userRecord;
    }

    private static Savings_Group__c makeGroup(String name, Id administratorId) {
        return new Savings_Group__c(
            Name = name,
            Group_Type__c = 'Fixed Savings',
            Status__c = 'Active',
            Contribution_Amount__c = 5000,
            Frequency__c = 'Monthly',
            Platform_Administrator__c = administratorId
        );
    }

    @IsTest
    static void groupAndMemberSharesFollowAssignmentAndMembershipChanges() {
        User firstAdmin = makeUser('platforma');
        User secondAdmin = makeUser('platformb');
        Savings_Group__c firstGroup = makeGroup('Platform Scope A', firstAdmin.Id);
        Savings_Group__c secondGroup = makeGroup('Platform Scope B', secondAdmin.Id);
        Member__c firstMember = new Member__c(
            Name = 'Platform Member A', OwnerId = UserInfo.getUserId()
        );
        Member__c secondMember = new Member__c(
            Name = 'Platform Member B', OwnerId = UserInfo.getUserId()
        );
        Membership__c firstMembership = new Membership__c(
            Member__c = firstMember.Id,
            Savings_Group__c = firstGroup.Id,
            Status__c = 'Active',
            Join_Date__c = Date.today()
        );
        Membership__c secondMembership = new Membership__c(
            Member__c = secondMember.Id,
            Savings_Group__c = secondGroup.Id,
            Status__c = 'Active',
            Join_Date__c = Date.today()
        );
        User staffOwner = [SELECT Id FROM User WHERE Id = :UserInfo.getUserId()];
        System.runAs(staffOwner) {
            insert new List<Savings_Group__c>{ firstGroup, secondGroup };
            insert new List<Member__c>{ firstMember, secondMember };
            firstMembership.Member__c = firstMember.Id;
            firstMembership.Savings_Group__c = firstGroup.Id;
            secondMembership.Member__c = secondMember.Id;
            secondMembership.Savings_Group__c = secondGroup.Id;
            insert new List<Membership__c>{ firstMembership, secondMembership };
        }

        Set<Id> groupIds = new Set<Id>{ firstGroup.Id, secondGroup.Id };
        Set<Id> memberIds = new Set<Id>{ firstMember.Id, secondMember.Id };
        List<Savings_Group__Share> existingGroupShares = [
            SELECT Id FROM Savings_Group__Share
            WHERE ParentId IN :groupIds
              AND RowCause = 'Group_Platform_Admin_Access__c'
        ];
        List<Member__Share> existingMemberShares = [
            SELECT Id FROM Member__Share
            WHERE ParentId IN :memberIds
              AND RowCause = 'Group_Platform_Admin_Access__c'
        ];
        if (!existingGroupShares.isEmpty()) delete existingGroupShares;
        if (!existingMemberShares.isEmpty()) delete existingMemberShares;
        PlatformAdministratorSharingService.syncGroups(groupIds, memberIds);
        // Repeating reconciliation must remain idempotent.
        PlatformAdministratorSharingService.syncGroups(groupIds, memberIds);

        System.assertEquals(1, [
            SELECT COUNT() FROM Savings_Group__Share
            WHERE ParentId = :firstGroup.Id
              AND UserOrGroupId = :firstAdmin.Id
              AND RowCause = 'Group_Platform_Admin_Access__c'
        ]);
        System.assertEquals(1, [
            SELECT COUNT() FROM Savings_Group__Share
            WHERE ParentId = :secondGroup.Id
              AND UserOrGroupId = :secondAdmin.Id
              AND RowCause = 'Group_Platform_Admin_Access__c'
        ]);
        System.assertEquals(1, [
            SELECT COUNT() FROM Member__Share
            WHERE ParentId = :firstMember.Id
              AND UserOrGroupId = :firstAdmin.Id
              AND RowCause = 'Group_Platform_Admin_Access__c'
        ]);
        System.assertEquals(1, [
            SELECT COUNT() FROM Member__Share
            WHERE ParentId = :secondMember.Id
              AND UserOrGroupId = :secondAdmin.Id
              AND RowCause = 'Group_Platform_Admin_Access__c'
        ]);

        System.runAs(staffOwner) {
            firstGroup.Platform_Administrator__c = secondAdmin.Id;
            update firstGroup;
        }

        System.assertEquals(0, [
            SELECT COUNT() FROM Savings_Group__Share
            WHERE ParentId = :firstGroup.Id
              AND UserOrGroupId = :firstAdmin.Id
              AND RowCause = 'Group_Platform_Admin_Access__c'
        ]);
        System.assertEquals(1, [
            SELECT COUNT() FROM Savings_Group__Share
            WHERE ParentId = :firstGroup.Id
              AND UserOrGroupId = :secondAdmin.Id
              AND RowCause = 'Group_Platform_Admin_Access__c'
        ]);
        System.assertEquals(0, [
            SELECT COUNT() FROM Member__Share
            WHERE ParentId = :firstMember.Id
              AND UserOrGroupId = :firstAdmin.Id
              AND RowCause = 'Group_Platform_Admin_Access__c'
        ]);
        System.assertEquals(1, [
            SELECT COUNT() FROM Member__Share
            WHERE ParentId = :firstMember.Id
              AND UserOrGroupId = :secondAdmin.Id
              AND RowCause = 'Group_Platform_Admin_Access__c'
        ]);

        System.runAs(staffOwner) {
            firstMembership.Status__c = 'Left';
            update firstMembership;
        }
        System.assertEquals(0, [
            SELECT COUNT() FROM Member__Share
            WHERE ParentId = :firstMember.Id
              AND UserOrGroupId = :secondAdmin.Id
              AND RowCause = 'Group_Platform_Admin_Access__c'
        ]);
        System.assertEquals(1, [
            SELECT COUNT() FROM Savings_Group__Share
            WHERE ParentId = :firstGroup.Id
              AND UserOrGroupId = :secondAdmin.Id
              AND RowCause = 'Group_Platform_Admin_Access__c'
        ]);

        System.runAs(staffOwner) {
            firstGroup.Platform_Administrator__c = null;
            update firstGroup;
        }
        System.assertEquals(0, [
            SELECT COUNT() FROM Savings_Group__Share
            WHERE ParentId = :firstGroup.Id
              AND RowCause = 'Group_Platform_Admin_Access__c'
        ]);
    }
}