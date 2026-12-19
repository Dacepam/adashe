@IsTest
private class MembershipSharingServiceCoverageTest {

    private static User createTestUser(String prefix) {
        Profile profileRecord = [
            SELECT Id FROM Profile WHERE Name = 'Standard User' LIMIT 1
        ];

        String uniqueValue = prefix + '.' + System.now().getTime()
            + '.' + Crypto.getRandomInteger() + '@adashe.test';

        User newUser = new User(
            Alias = 'adshusr',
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

    private static Savings_Group__c createGroup(String groupName, Id adminId) {
        Savings_Group__c groupRecord = new Savings_Group__c(
            Name = groupName,
            Group_Type__c = 'Fixed Savings',
            Status__c = 'Active',
            Contribution_Amount__c = 5000,
            Frequency__c = 'Monthly',
            Admin__c = adminId
        );
        insert groupRecord;
        return groupRecord;
    }

    private static Boolean hasGroupShare(Id groupId, Id userId, String reason) {
        return [
            SELECT COUNT()
            FROM Savings_Group__Share
            WHERE ParentId = :groupId
              AND UserOrGroupId = :userId
              AND RowCause = :reason
        ] > 0;
    }

    private static Boolean hasMemberShare(Id memberId, Id userId) {
        return [
            SELECT COUNT()
            FROM Member__Share
            WHERE ParentId = :memberId
              AND UserOrGroupId = :userId
              AND RowCause = 'Portal_Member_Access__c'
        ] > 0;
    }

    private static Boolean hasChairmanMemberShare(Id memberId, Id userId) {
        return [
            SELECT COUNT()
            FROM Member__Share
            WHERE ParentId = :memberId
              AND UserOrGroupId = :userId
              AND RowCause = 'Group_Chairman_Access__c'
        ] > 0;
    }

    @IsTest
    static void handlesNullAndEmptyInputs() {
        Test.startTest();
        MembershipSharingService.syncGroups(null);
        MembershipSharingService.syncGroups(new Set<Id>());
        MembershipSharingService.syncMemberShares(null);
        MembershipSharingService.syncMemberShares(new Set<Id>());
        MembershipSharingService.syncGroupsForMembers(null);
        MembershipSharingService.syncGroupsForMembers(new Set<Id>());
        Test.stopTest();

        System.assert(true, 'Null and empty inputs should be safe no-ops.');
    }

    @IsTest
    static void createsAndRevokesMemberAndAdminShares() {
        User memberUser = createTestUser('share.member');
        User adminUser = createTestUser('share.admin');

        Savings_Group__c groupRecord =
            createGroup('Sharing Coverage Group', adminUser.Id);

        Member__c member = new Member__c(
            Name = 'Sharing Coverage Member',
            User__c = memberUser.Id
        );
        insert member;

        Membership__c membership = new Membership__c(
            Member__c = member.Id,
            Savings_Group__c = groupRecord.Id,
            Status__c = 'Active',
            Join_Date__c = Date.today()
        );
        insert membership;

        Test.startTest();
        MembershipSharingService.syncGroupsForMembers(
            new Set<Id>{member.Id}
        );
        Test.stopTest();

        System.assert(
            hasGroupShare(
                groupRecord.Id,
                memberUser.Id,
                'Group_Membership_Access__c'
            ),
            'Active members should receive group read access.'
        );

        System.assert(
            hasGroupShare(
                groupRecord.Id,
                adminUser.Id,
                'Group_Admin_Access__c'
            ),
            'The group admin should receive group edit access.'
        );

        System.assert(
            hasMemberShare(member.Id, memberUser.Id),
            'A linked member should receive access to their Member record.'
        );
        System.assert(
            hasChairmanMemberShare(member.Id, adminUser.Id),
            'The group chairman should receive read access to the roster member record.'
        );

        // Verify that reconciliation restores the intended access levels.
        Savings_Group__Share memberShare = [
            SELECT Id, AccessLevel
            FROM Savings_Group__Share
            WHERE ParentId = :groupRecord.Id
              AND UserOrGroupId = :memberUser.Id
              AND RowCause = 'Group_Membership_Access__c'
            LIMIT 1
        ];
        memberShare.AccessLevel = 'Edit';
        update memberShare;

        Savings_Group__Share adminShare = [
            SELECT Id, AccessLevel
            FROM Savings_Group__Share
            WHERE ParentId = :groupRecord.Id
              AND UserOrGroupId = :adminUser.Id
              AND RowCause = 'Group_Admin_Access__c'
            LIMIT 1
        ];
        adminShare.AccessLevel = 'Read';
        update adminShare;

        MembershipSharingService.syncGroups(new Set<Id>{groupRecord.Id});

        memberShare = [
            SELECT AccessLevel FROM Savings_Group__Share WHERE Id = :memberShare.Id
        ];
        adminShare = [
            SELECT AccessLevel FROM Savings_Group__Share WHERE Id = :adminShare.Id
        ];

        System.assertEquals('Read', memberShare.AccessLevel);
        System.assertEquals('Edit', adminShare.AccessLevel);

        User replacementAdmin = createTestUser('share.newadmin');
        groupRecord.Admin__c = replacementAdmin.Id;
        update groupRecord;
        MembershipSharingService.syncGroups(new Set<Id>{groupRecord.Id});
        System.assertEquals(false, hasChairmanMemberShare(member.Id, adminUser.Id),
            'Changing the assigned chairman must revoke the prior chairman roster share.');
        System.assert(hasChairmanMemberShare(member.Id, replacementAdmin.Id),
            'The newly assigned chairman must receive roster read access.');

        // Leaving the group must revoke membership-based group access.
        membership.Status__c = 'Left';
        update membership;
        MembershipSharingService.syncGroups(new Set<Id>{groupRecord.Id});

        System.assertEquals(
            false,
            hasGroupShare(
                groupRecord.Id,
                memberUser.Id,
                'Group_Membership_Access__c'
            )
        );
        System.assertEquals(false, hasChairmanMemberShare(member.Id, replacementAdmin.Id),
            'Ending the membership must revoke the chairman roster share.');

        // Removing the admin must revoke the admin share.
        groupRecord.Admin__c = null;
        update groupRecord;
        MembershipSharingService.syncGroups(new Set<Id>{groupRecord.Id});

        System.assertEquals(
            false,
            hasGroupShare(
                groupRecord.Id,
                adminUser.Id,
                'Group_Admin_Access__c'
            )
        );

        // Unlinking the member must revoke the Member record share.
        member.User__c = null;
        update member;
        MembershipSharingService.syncMemberShares(new Set<Id>{member.Id});

        System.assertEquals(false, hasMemberShare(member.Id, memberUser.Id));
    }

    @IsTest
    static void ownerDoesNotReceiveRedundantAdminShare() {
        Savings_Group__c groupRecord = new Savings_Group__c(
            Name = 'Owner Admin Group',
            Group_Type__c = 'Fixed Savings',
            Status__c = 'Active',
            Contribution_Amount__c = 5000,
            Frequency__c = 'Monthly',
            Admin__c = UserInfo.getUserId()
        );
        insert groupRecord;

        Test.startTest();
        MembershipSharingService.syncGroups(new Set<Id>{groupRecord.Id});
        Test.stopTest();

        System.assertEquals(
            0,
            [
                SELECT COUNT()
                FROM Savings_Group__Share
                WHERE ParentId = :groupRecord.Id
                  AND UserOrGroupId = :UserInfo.getUserId()
                  AND RowCause = 'Group_Admin_Access__c'
            ]
        );
    }
}
