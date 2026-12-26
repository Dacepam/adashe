@IsTest
private class ChairmanJoinRequestControllerTest {
    private static final String USERNAME =
        'phase5.chair.' + UserInfo.getOrganizationId() + '@adashe.test';

    @TestSetup
    static void setupData() {
        Profile standardProfile = [
            SELECT Id FROM Profile WHERE Name = 'Standard User' LIMIT 1
        ];
        User chairman = new User(
            Alias = 'p5chair',
            Email = USERNAME,
            EmailEncodingKey = 'UTF-8',
            LastName = 'Phase5Chairman',
            LanguageLocaleKey = 'en_US',
            LocaleSidKey = 'en_US',
            TimeZoneSidKey = 'Africa/Lagos',
            ProfileId = standardProfile.Id,
            Username = USERNAME
        );
        User runningUser = [SELECT Id FROM User WHERE Id = :UserInfo.getUserId()];
        System.runAs(runningUser) {
            insert chairman;
        }

        insert new Member__c(Name = 'Phase 5 Join Request Member');

        insert new List<Savings_Group__c>{
            new Savings_Group__c(
                Name = 'Phase 5 Chairman Group',
                Status__c = 'Active',
                Group_Type__c = 'Fixed Savings',
                Contribution_Amount__c = 5000,
                Frequency__c = 'Monthly',
                Admin__c = chairman.Id
            ),
            new Savings_Group__c(
                Name = 'Phase 5 Other Chairman Group',
                Status__c = 'Active',
                Group_Type__c = 'Fixed Savings',
                Contribution_Amount__c = 5000,
                Frequency__c = 'Monthly'
            )
        };

        PermissionSet chairmanPermission = [
            SELECT Id
            FROM PermissionSet
            WHERE Name = 'Adashe_Chairman_Join_Requests'
            LIMIT 1
        ];
        System.runAs(runningUser) {
            insert new PermissionSetAssignment(
                AssigneeId = chairman.Id,
                PermissionSetId = chairmanPermission.Id
            );
        }
    }

    private static User getChairman() {
        return [SELECT Id FROM User WHERE Username = :USERNAME LIMIT 1];
    }

    private static Member__c getMember() {
        return [SELECT Id FROM Member__c WHERE Name = 'Phase 5 Join Request Member' LIMIT 1];
    }

    private static Savings_Group__c getChairmanGroup() {
        return [SELECT Id FROM Savings_Group__c WHERE Name = 'Phase 5 Chairman Group' LIMIT 1];
    }

    private static Savings_Group__c getOtherGroup() {
        return [SELECT Id FROM Savings_Group__c WHERE Name = 'Phase 5 Other Chairman Group' LIMIT 1];
    }

    private static Group_Join_Request__c createRequest(Id groupId, String keyValue) {
        Group_Join_Request__c requestRecord = new Group_Join_Request__c(
            Member__c = getMember().Id,
            Savings_Group__c = groupId,
            Request_Status__c = 'Pending',
            Request_Message__c = 'Please consider my application.',
            Submitted_At__c = System.now(),
            Request_Key__c = keyValue
        );
        Database.insert(requestRecord, AccessLevel.SYSTEM_MODE);
        return requestRecord;
    }

    @IsTest
    static void chairmanSeesOnlyAssignedGroupsAndPendingRequests() {
        User chairman = getChairman();
        Savings_Group__c assignedGroup = getChairmanGroup();
        createRequest(assignedGroup.Id, 'test-member:' + assignedGroup.Id);
        System.runAs(chairman) {
            List<ChairmanJoinRequestController.GroupOption> groups =
                ChairmanJoinRequestController.getMyChairmanGroups();
            System.assertEquals(1, groups.size());
            System.assertEquals(assignedGroup.Id, groups[0].groupId);

            List<ChairmanJoinRequestController.RequestRow> requests =
                ChairmanJoinRequestController.getPendingRequests(assignedGroup.Id);
            System.assertEquals(1, requests.size());
            System.assertEquals('Phase 5 Join Request Member', requests[0].memberName);
        }
    }

    @IsTest
    static void approvalCreatesActiveMembershipAndRecordsDecision() {
        User chairman = getChairman();
        Savings_Group__c groupRecord = getChairmanGroup();
        Group_Join_Request__c requestRecord =
            createRequest(groupRecord.Id, 'approve:' + groupRecord.Id);
        System.runAs(chairman) {
            Test.startTest();
            Id decidedId = ChairmanJoinRequestController.decideJoinRequest(
                requestRecord.Id, 'Approved', 'Identity checked.'
            );
            Test.stopTest();
            System.assertEquals(requestRecord.Id, decidedId);
        }

        Group_Join_Request__c savedRequest = [
            SELECT Request_Status__c, Request_Key__c, Decision_At__c,
                   Decision_By__c, Decision_Notes__c
            FROM Group_Join_Request__c
            WHERE Id = :requestRecord.Id
            WITH SYSTEM_MODE
        ];
        System.assertEquals('Approved', savedRequest.Request_Status__c);
        System.assertEquals(null, savedRequest.Request_Key__c);
        System.assertNotEquals(null, savedRequest.Decision_At__c);
        System.assertEquals(chairman.Id, savedRequest.Decision_By__c);
        System.assertEquals('Identity checked.', savedRequest.Decision_Notes__c);

        Membership__c membership = [
            SELECT Status__c, Join_Date__c, Activation_Date__c
            FROM Membership__c
            WHERE Member__c = :getMember().Id
              AND Savings_Group__c = :groupRecord.Id
            WITH SYSTEM_MODE
            LIMIT 1
        ];
        System.assertEquals('Active', membership.Status__c);
        System.assertNotEquals(null, membership.Join_Date__c,
            'Approved membership must have a join date.');
        System.assertNotEquals(null, membership.Activation_Date__c);
        System.assert(membership.Activation_Date__c >= membership.Join_Date__c,
            'Activation date must not precede the membership join date.');
    }

    @IsTest
    static void rejectionDoesNotCreateMembership() {
        User chairman = getChairman();
        Savings_Group__c groupRecord = getChairmanGroup();
        Group_Join_Request__c requestRecord =
            createRequest(groupRecord.Id, 'reject:' + groupRecord.Id);
        System.runAs(chairman) {
            ChairmanJoinRequestController.decideJoinRequest(
                requestRecord.Id, 'Rejected', 'Does not meet group criteria.'
            );
        }
        Group_Join_Request__c savedRequest = [
            SELECT Request_Status__c, Decision_By__c, Decision_Notes__c
            FROM Group_Join_Request__c
            WHERE Id = :requestRecord.Id
            WITH SYSTEM_MODE
        ];
        System.assertEquals('Rejected', savedRequest.Request_Status__c);
        System.assertEquals(chairman.Id, savedRequest.Decision_By__c);
        System.assertEquals('Does not meet group criteria.', savedRequest.Decision_Notes__c);
        System.assertEquals(0, [
            SELECT COUNT()
            FROM Membership__c
            WHERE Member__c = :getMember().Id
              AND Savings_Group__c = :groupRecord.Id
            WITH SYSTEM_MODE
        ]);
    }

    @IsTest
    static void chairmanCannotReadOrDecideAnotherGroupsRequests() {
        User chairman = getChairman();
        Savings_Group__c otherGroup = getOtherGroup();
        Group_Join_Request__c requestRecord =
            createRequest(otherGroup.Id, 'other:' + otherGroup.Id);
        System.runAs(chairman) {
            Boolean listBlocked = false;
            try {
                ChairmanJoinRequestController.getPendingRequests(otherGroup.Id);
            } catch (AuraHandledException expectedError) {
                listBlocked = true;
            }
            System.assertEquals(true, listBlocked);

            Boolean decisionBlocked = false;
            try {
                ChairmanJoinRequestController.decideJoinRequest(
                    requestRecord.Id, 'Approved', null
                );
            } catch (AuraHandledException expectedError) {
                decisionBlocked = true;
            }
            System.assertEquals(true, decisionBlocked);
        }
    }

    @IsTest
    static void duplicateMembershipAndRepeatedDecisionAreBlocked() {
        User chairman = getChairman();
        Savings_Group__c groupRecord = getChairmanGroup();
        Group_Join_Request__c requestRecord =
            createRequest(groupRecord.Id, 'duplicate:' + groupRecord.Id);
        insert new Membership__c(
            Member__c = getMember().Id,
            Savings_Group__c = groupRecord.Id,
            Status__c = 'Active',
            Join_Date__c = Date.today()
        );

        System.runAs(chairman) {
            Boolean duplicateBlocked = false;
            try {
                ChairmanJoinRequestController.decideJoinRequest(
                    requestRecord.Id, 'Approved', null
                );
            } catch (AuraHandledException expectedError) {
                duplicateBlocked = true;
            }
            System.assertEquals(true, duplicateBlocked);
        }

        Group_Join_Request__c stillPending = [
            SELECT Request_Status__c
            FROM Group_Join_Request__c
            WHERE Id = :requestRecord.Id
            WITH SYSTEM_MODE
        ];
        System.assertEquals('Pending', stillPending.Request_Status__c);
    }

    @IsTest
    static void invalidDecisionAndOversizedNotesAreRejected() {
        User chairman = getChairman();
        Savings_Group__c groupRecord = getChairmanGroup();
        Group_Join_Request__c requestRecord =
            createRequest(groupRecord.Id, 'invalid:' + groupRecord.Id);
        System.runAs(chairman) {
            Boolean invalidDecisionBlocked = false;
            try {
                ChairmanJoinRequestController.decideJoinRequest(
                    requestRecord.Id, 'Withdrawn', null
                );
            } catch (AuraHandledException expectedError) {
                invalidDecisionBlocked = true;
            }
            System.assertEquals(true, invalidDecisionBlocked);

            String oversizedNotes = '';
            for (Integer i = 0; i < 1001; i++) oversizedNotes += 'x';
            Boolean oversizedNotesBlocked = false;
            try {
                ChairmanJoinRequestController.decideJoinRequest(
                    requestRecord.Id, 'Rejected', oversizedNotes
                );
            } catch (AuraHandledException expectedError) {
                oversizedNotesBlocked = true;
            }
            System.assertEquals(true, oversizedNotesBlocked);
        }
    }
}