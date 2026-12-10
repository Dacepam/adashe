@IsTest
private with sharing class MembershipSharingServiceTest {

    private static User createTestUser() {
        Profile standardProfile = [
            SELECT Id
            FROM Profile
            WHERE Name = 'Standard User'
            LIMIT 1
        ];

        String uniqueName = 'group.member.' + UserInfo.getOrganizationId()
            + '.' + System.now().getTime() + '.' + Crypto.getRandomInteger()
            + '@adashe.test';

        User testUser = new User(
            Alias = 'grpuser',
            Email = uniqueName,
            EmailEncodingKey = 'UTF-8',
            LastName = 'Group Member',
            LanguageLocaleKey = 'en_US',
            LocaleSidKey = 'en_US',
            TimeZoneSidKey = 'Africa/Lagos',
            ProfileId = standardProfile.Id,
            Username = uniqueName
        );

        insert testUser;
        return testUser;
    }

    @IsTest
    static void testMemberCanReadOwnGroupButNotAnotherGroup() {
        User memberUser = createTestUser();
        User groupAdminUser = createTestUser();

        Savings_Group__c ownGroup = new Savings_Group__c(
            Name = 'Member Own Group',
            Group_Type__c = 'Fixed Savings',
            Status__c = 'Active',
            Contribution_Amount__c = 5000,
            Frequency__c = 'Monthly',
            Admin__c = groupAdminUser.Id
        );

        Savings_Group__c otherGroup = new Savings_Group__c(
            Name = 'Another Group',
            Group_Type__c = 'Fixed Savings',
            Status__c = 'Active',
            Contribution_Amount__c = 7000,
            Frequency__c = 'Monthly'
        );

        insert new List<Savings_Group__c>{ ownGroup, otherGroup };

        Member__c member = new Member__c(
            Name = 'Linked Member',
            User__c = memberUser.Id
        );
        insert member;
        Member__c unlinkedMember = new Member__c(Name = 'Unlinked Member');
        insert unlinkedMember;

        Membership__c membership = new Membership__c(
            Member__c = member.Id,
            Savings_Group__c = ownGroup.Id,
            Status__c = 'Active',
            Join_Date__c = Date.today()
        );
        insert membership;

        Savings_Cycle__c ownCycle = new Savings_Cycle__c(
            Name = 'Own Group Cycle',
            Savings_Group__c = ownGroup.Id,
            Start_Date__c = Date.today().addDays(1),
            End_Date__c = Date.today().addDays(30),
            Status__c = 'Draft'
        );

        Savings_Cycle__c otherCycle = new Savings_Cycle__c(
            Name = 'Other Group Cycle',
            Savings_Group__c = otherGroup.Id,
            Start_Date__c = Date.today().addDays(1),
            End_Date__c = Date.today().addDays(30),
            Status__c = 'Draft'
        );

        insert new List<Savings_Cycle__c>{ ownCycle, otherCycle };

        Cycle_Change_Log__c ownLog = new Cycle_Change_Log__c(
            Savings_Cycle__c = ownCycle.Id,
            Field_Changed__c = 'Status__c',
            Old_Value__c = 'Draft',
            New_Value__c = 'Active',
            Changed_By__c = UserInfo.getUserId(),
            Reason__c = 'Test'
        );

        Cycle_Change_Log__c otherLog = new Cycle_Change_Log__c(
            Savings_Cycle__c = otherCycle.Id,
            Field_Changed__c = 'Status__c',
            Old_Value__c = 'Draft',
            New_Value__c = 'Active',
            Changed_By__c = UserInfo.getUserId(),
            Reason__c = 'Test'
        );

        insert new List<Cycle_Change_Log__c>{ ownLog, otherLog };

        Contribution__c ownContribution = new Contribution__c(
            Savings_Cycle__c = ownCycle.Id,
            Membership__c = membership.Id,
            Due_Date__c = Date.today().addDays(1),
            Amount_Due__c = 5000,
            Amount_Paid__c = 0,
            Status__c = 'Pending',
            Interest_Eligible__c = false
        );

        Contribution__c otherContribution = new Contribution__c(
            Savings_Cycle__c = otherCycle.Id,
            Due_Date__c = Date.today().addDays(1),
            Amount_Due__c = 7000,
            Amount_Paid__c = 0,
            Status__c = 'Pending',
            Interest_Eligible__c = false
        );

        insert new List<Contribution__c>{ ownContribution, otherContribution };

        System.runAs(memberUser) {
            System.assertEquals(1, [SELECT COUNT() FROM Member__c WHERE Id = :member.Id]);
            System.assertEquals(0, [SELECT COUNT() FROM Member__c WHERE Id = :unlinkedMember.Id]);
            System.assertEquals(
                1,
                [SELECT COUNT() FROM Savings_Group__c WHERE Id = :ownGroup.Id]
            );
            System.assertEquals(
                0,
                [SELECT COUNT() FROM Savings_Group__c WHERE Id = :otherGroup.Id]
            );

            System.assertEquals(
                1,
                [SELECT COUNT() FROM Savings_Cycle__c WHERE Id = :ownCycle.Id]
            );
            System.assertEquals(
                0,
                [SELECT COUNT() FROM Savings_Cycle__c WHERE Id = :otherCycle.Id]
            );

            System.assertEquals(
                1,
                [SELECT COUNT() FROM Cycle_Change_Log__c WHERE Id = :ownLog.Id]
            );
            System.assertEquals(
                0,
                [SELECT COUNT() FROM Cycle_Change_Log__c WHERE Id = :otherLog.Id]
            );

            System.assertEquals(
                1,
                [SELECT COUNT() FROM Contribution__c WHERE Id = :ownContribution.Id]
            );
            System.assertEquals(
                0,
                [SELECT COUNT() FROM Contribution__c WHERE Id = :otherContribution.Id]
            );
        }

        System.runAs(groupAdminUser) {
            System.assertEquals(1, [SELECT COUNT() FROM Savings_Group__c WHERE Id = :ownGroup.Id]);
            System.assertEquals(0, [SELECT COUNT() FROM Savings_Group__c WHERE Id = :otherGroup.Id]);
        }

        // Leaving the group must revoke membership-based access.
        membership.Status__c = 'Left';
        update membership;

        System.runAs(memberUser) {
            System.assertEquals(
                0,
                [SELECT COUNT() FROM Savings_Group__c WHERE Id = :ownGroup.Id]
            );
            System.assertEquals(
                0,
                [SELECT COUNT() FROM Savings_Cycle__c WHERE Id = :ownCycle.Id]
            );
            System.assertEquals(
                0,
                [SELECT COUNT() FROM Cycle_Change_Log__c WHERE Id = :ownLog.Id]
            );
            System.assertEquals(
                0,
                [SELECT COUNT() FROM Contribution__c WHERE Id = :ownContribution.Id]
            );
        }
    }
}
