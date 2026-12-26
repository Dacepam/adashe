@IsTest
private class MemberGroupDiscoveryControllerTest {
    private static final String MEMBER_USERNAME = 'phase5.member.' + UserInfo.getOrganizationId() + '@adashe.test';

    @TestSetup
    static void setupData() {
        Profile standardProfile = [SELECT Id FROM Profile WHERE Name = 'Standard User' LIMIT 1];
        User memberUser = new User(
            Alias = 'p5member',
            Email = MEMBER_USERNAME,
            EmailEncodingKey = 'UTF-8',
            LastName = 'Phase5Member',
            LanguageLocaleKey = 'en_US',
            LocaleSidKey = 'en_US',
            TimeZoneSidKey = 'Africa/Lagos',
            ProfileId = standardProfile.Id,
            Username = MEMBER_USERNAME
        );
        insert memberUser;

        // Create the custom Member record without a User link while in runAs.
        // The existing MemberUserLinkGuard performs a cross-record lookup when
        // User__c is populated; linking it under the original test context
        // avoids executing that query as the newly-created Standard User.
        System.runAs(memberUser) {
            insert new Member__c(Name = 'Phase 5 Test Member');
            insert new List<Savings_Group__c>{
                new Savings_Group__c(Name='Phase 5 Discoverable Alpha', Status__c='Active',
                    Group_Type__c='Fixed Savings', Contribution_Amount__c=5000, Frequency__c='Monthly',
                    Description__c='Open monthly savings group'),
                new Savings_Group__c(Name='Phase 5 Discoverable Beta', Status__c='Active',
                    Group_Type__c='Rotating', Contribution_Amount__c=2500, Frequency__c='Weekly',
                    Description__c='Weekly rotating group'),
                new Savings_Group__c(Name='Phase 5 Inactive Group', Status__c='Inactive',
                    Group_Type__c='Fixed Savings', Contribution_Amount__c=1000, Frequency__c='Monthly')
            };
        }

        Member__c member = [
            SELECT Id FROM Member__c WHERE Name = 'Phase 5 Test Member' LIMIT 1
        ];
        member.User__c = memberUser.Id;
        update member;
    }

    private static User getMemberUser() {
        return [SELECT Id FROM User WHERE Username = :MEMBER_USERNAME LIMIT 1];
    }

    private static Savings_Group__c getActiveGroup() {
        return [SELECT Id FROM Savings_Group__c WHERE Name = 'Phase 5 Discoverable Alpha' LIMIT 1];
    }

    @IsTest
    static void discoversOnlyActiveGroupsAndPaginates() {
        User memberUser = getMemberUser();
        System.runAs(memberUser) {
            MemberGroupDiscoveryController.GroupPage firstPage =
                MemberGroupDiscoveryController.getDiscoverableGroups(null, 1, 1);
            System.assertEquals(2, firstPage.totalCount);
            System.assertEquals(1, firstPage.groups.size());
            System.assertEquals(true, firstPage.hasMore);

            MemberGroupDiscoveryController.GroupPage filtered =
                MemberGroupDiscoveryController.getDiscoverableGroups('Beta', 1, 12);
            System.assertEquals(1, filtered.totalCount);
            System.assertEquals('Phase 5 Discoverable Beta', filtered.groups[0].groupName);
        }
    }

    @IsTest
    static void submitsAndTracksMemberRequest() {
        User memberUser = getMemberUser();
        Savings_Group__c groupRecord = getActiveGroup();
        System.runAs(memberUser) {
            Id requestId = MemberGroupDiscoveryController.submitJoinRequest(groupRecord.Id, 'I would like to join.');
            System.assertNotEquals(null, requestId);

            List<MemberGroupDiscoveryController.JoinRequestRow> rows =
                MemberGroupDiscoveryController.getMyJoinRequests();
            System.assertEquals(1, rows.size());
            System.assertEquals(groupRecord.Id, rows[0].groupId);
            System.assertEquals('Pending', rows[0].status);
            System.assertEquals('I would like to join.', rows[0].message);

            MemberGroupDiscoveryController.GroupPage available =
                MemberGroupDiscoveryController.getDiscoverableGroups(null, 1, 12);
            System.assertEquals(1, available.totalCount,
                'A group with a pending request must not be offered for a second request.');
        }
    }

    @IsTest
    static void preventsDuplicateAndInactiveRequests() {
        User memberUser = getMemberUser();
        Savings_Group__c activeGroup = getActiveGroup();
        Savings_Group__c inactiveGroup = [
            SELECT Id FROM Savings_Group__c WHERE Name = 'Phase 5 Inactive Group' LIMIT 1
        ];
        System.runAs(memberUser) {
            MemberGroupDiscoveryController.submitJoinRequest(activeGroup.Id, null);
            Boolean duplicateBlocked = false;
            try {
                MemberGroupDiscoveryController.submitJoinRequest(activeGroup.Id, null);
            } catch (AuraHandledException expectedError) {
                duplicateBlocked = true;
            }
            System.assertEquals(true, duplicateBlocked);

            Boolean inactiveBlocked = false;
            try {
                MemberGroupDiscoveryController.submitJoinRequest(inactiveGroup.Id, null);
            } catch (AuraHandledException expectedError) {
                inactiveBlocked = true;
            }
            System.assertEquals(true, inactiveBlocked);
        }
    }

    @IsTest
    static void rejectsUnlinkedLogin() {
        User memberUser = getMemberUser();
        System.runAs(memberUser) {
            delete [SELECT Id FROM Member__c WHERE User__c = :memberUser.Id];
            Boolean rejected = false;
            try {
                MemberGroupDiscoveryController.getMyJoinRequests();
            } catch (AuraHandledException expectedError) {
                rejected = true;
            }
            System.assertEquals(true, rejected);
        }
    }
}