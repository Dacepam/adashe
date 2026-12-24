@IsTest
private class MembershipSharingServiceCoverageTest {

    private static final String GROUP_NAME = 'Sharing Coverage Group';
    private static final String MEMBER_NAME = 'Sharing Coverage Member';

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

    @TestSetup
    static void setupSharingFixture() {
        User memberUser = createTestUser('share.member');
        User adminUser = createTestUser('share.admin');

        Savings_Group__c groupRecord = new Savings_Group__c(
            Name = GROUP_NAME,
            Group_Type__c = 'Fixed Savings',
            Status__c = 'Active',
            Contribution_Amount__c = 5000,
            Frequency__c = 'Monthly',
            Admin__c = adminUser.Id
        );
        insert groupRecord;

        Member__c member = new Member__c(
            Name = MEMBER_NAME,
            User__c = memberUser.Id
        );
        insert member;

        insert new Membership__c(
            Member__c = member.Id,
            Savings_Group__c = groupRecord.Id,
            Status__c = 'Active',
            Join_Date__c = Date.today()
        );
    }

    private static User getMemberUser() {
        return [
            SELECT Id FROM User WHERE LastName = 'share.member' LIMIT 1
        ];
    }

    private static User getAdminUser() {
        return [
            SELECT Id FROM User WHERE LastName = 'share.admin' LIMIT 1
        ];
    }

    private static Savings_Group__c getGroup() {
        return [
            SELECT Id, Admin__c
            FROM Savings_Group__c
            WHERE Name = :GROUP_NAME
            LIMIT 1
        ];
    }

    private static Member__c getMember() {
        return [
            SELECT Id, User__c
            FROM Member__c
            WHERE Name = :MEMBER_NAME
            LIMIT 1
        ];
    }

    private static Membership__c getMembership() {
        return [
            SELECT Id, Member__c, Status__c
            FROM Membership__c
            WHERE Savings_Group__r.Name = :GROUP_NAME
            LIMIT 1
        ];
    }

    private static Boolean hasGroupShare(
        Id groupId, Id userId, String reason
    ) {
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

    private static Boolean hasChairmanMemberShare(
        Id memberId, Id userId
    ) {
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
    static void createsExpectedMemberAndAdminShares() {
        Savings_Group__c groupRecord = getGroup();
        Member__c member = getMember();
        User memberUser = getMemberUser();
        User adminUser = getAdminUser();

        MembershipSharingService.syncGroupsForMembers(
            new Set<Id>{ member.Id }
        );

        System.assert(
            hasGroupShare(
                groupRecord.Id, memberUser.Id,
                'Group_Membership_Access__c'
            ),
            'Active members should receive group read access.'
        );

        System.assert(
            hasGroupShare(
                groupRecord.Id, adminUser.Id,
                'Group_Admin_Access__c'
            ),
            'The group administrator should receive group edit access.'
        );

        System.assert(
            hasMemberShare(member.Id, memberUser.Id),
            'A linked member should receive access to their Member record.'
        );

        System.assert(
            hasChairmanMemberShare(member.Id, adminUser.Id),
            'The chairman should receive read access to the roster Member record.'
        );
    }

    @IsTest
    static void reconciliationRestoresExpectedAccessLevels() {
        Savings_Group__c groupRecord = getGroup();
        User memberUser = getMemberUser();
        User adminUser = getAdminUser();

        Savings_Group__Share memberShare = [
            SELECT Id, AccessLevel
            FROM Savings_Group__Share
            WHERE ParentId = :groupRecord.Id
              AND UserOrGroupId = :memberUser.Id
              AND RowCause = 'Group_Membership_Access__c'
            LIMIT 1
        ];

        Savings_Group__Share adminShare = [
            SELECT Id, AccessLevel
            FROM Savings_Group__Share
            WHERE ParentId = :groupRecord.Id
              AND UserOrGroupId = :adminUser.Id
              AND RowCause = 'Group_Admin_Access__c'
            LIMIT 1
        ];

        memberShare.AccessLevel = 'Edit';
        adminShare.AccessLevel = 'Read';
        update new List<Savings_Group__Share>{
            memberShare, adminShare
        };

        MembershipSharingService.syncGroups(
            new Set<Id>{ groupRecord.Id }
        );

        memberShare = [
            SELECT AccessLevel
            FROM Savings_Group__Share
            WHERE Id = :memberShare.Id
        ];
        adminShare = [
            SELECT AccessLevel
            FROM Savings_Group__Share
            WHERE Id = :adminShare.Id
        ];

        System.assertEquals('Read', memberShare.AccessLevel);
        System.assertEquals('Edit', adminShare.AccessLevel);
    }

    @IsTest
    static void chairmanReassignmentRevokesOldAndGrantsNewShare() {
        Savings_Group__c groupRecord = getGroup();
        Member__c member = getMember();
        User oldChairman = getAdminUser();
        User replacementChairman = createTestUser('share.newadmin');

        groupRecord.Admin__c = replacementChairman.Id;
        update groupRecord;

        System.assertEquals(
            false,
            hasChairmanMemberShare(member.Id, oldChairman.Id),
            'The former chairman must lose roster access.'
        );

        System.assert(
            hasChairmanMemberShare(member.Id, replacementChairman.Id),
            'The replacement chairman must receive roster read access.'
        );
    }

    @IsTest
    static void membershipTerminationRevokesMembershipAndChairmanShares() {
        Savings_Group__c groupRecord = getGroup();
        Member__c member = getMember();
        User memberUser = getMemberUser();
        User chairman = getAdminUser();

        Membership__c membership = getMembership();
        membership.Status__c = 'Left';
        update membership;

        System.assertEquals(
            false,
            hasGroupShare(
                groupRecord.Id, memberUser.Id,
                'Group_Membership_Access__c'
            ),
            'A former member must lose membership-based group access.'
        );

        System.assertEquals(
            false,
            hasChairmanMemberShare(member.Id, chairman.Id),
            'The chairman must lose roster access when membership ends.'
        );
    }

    @IsTest
    static void removingChairmanRevokesGroupAdminShare() {
        Savings_Group__c groupRecord = getGroup();
        User formerChairman = getAdminUser();

        groupRecord.Admin__c = null;
        update groupRecord;

        System.assertEquals(
            false,
            hasGroupShare(
                groupRecord.Id, formerChairman.Id,
                'Group_Admin_Access__c'
            ),
            'Removing the chairman must revoke the former administrator share.'
        );
    }

    @IsTest
    static void unlinkingMemberRevokesPortalMemberShare() {
        Member__c member = getMember();
        User memberUser = getMemberUser();

        member.User__c = null;
        update member;

        System.assertEquals(
            false,
            hasMemberShare(member.Id, memberUser.Id),
            'Unlinking a portal user must revoke their Member record share.'
        );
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

        MembershipSharingService.syncGroups(
            new Set<Id>{ groupRecord.Id }
        );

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
