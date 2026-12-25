@IsTest
private class StaffGroupOnboardingControllerTest {
    @TestSetup
    static void setupInvitationAdmin() {
        Profile p = [
            SELECT Id
            FROM Profile
            WHERE UserType = 'Standard'
            LIMIT 1
        ];

        User admin = new User(
            Alias = 'invadmin',
            Email = 'invadmin@example.org',
            EmailEncodingKey = 'UTF-8',
            LastName = 'InvitationAdmin',
            LanguageLocaleKey = 'en_US',
            LocaleSidKey = 'en_US',
            TimeZoneSidKey = 'Africa/Lagos',
            Username = 'staff.invitation.admin@example.org',
            ProfileId = p.Id
        );
        insert admin;

        PermissionSet platformAdminPermission = [
            SELECT Id
            FROM PermissionSet
            WHERE Name = 'Adashe_Platform_Admin'
            LIMIT 1
        ];

        insert new PermissionSetAssignment(
            AssigneeId = admin.Id,
            PermissionSetId = platformAdminPermission.Id
        );
    }

    @IsTest static void csvParserHandlesQuotedCommasAndEmbeddedNewlines() {
        List<List<String>> rows = StaffGroupOnboardingController.parseCsv('First Name,Last Name,Email\r\n"Ayo, Tola",Smith,ayo@example.com\r\nBola,"O\nNeil",bola@example.com');
        System.assertEquals(3, rows.size());
        System.assertEquals('Ayo, Tola', rows[1][0]);
        System.assertEquals('O\nNeil', rows[2][1]);
    }

    @IsTest static void csvParserRejectsUnclosedQuoteAndOversizedFile() {
        Boolean rejected = false;
        try { StaffGroupOnboardingController.parseCsv('First Name,Email\n"Ayo,ayo@example.com'); }
        catch (AuraHandledException expected) { rejected = true; }
        System.assertEquals(true, rejected);
        rejected = false;
        String chunk = '';
        for (Integer i = 0; i < 1000; i++) chunk += 'x';
        String oversized = '';
        for (Integer i = 0; i < 101; i++) oversized += chunk;
        oversized += 'x';
        try { StaffGroupOnboardingController.parseCsv(oversized); }
        catch (AuraHandledException expected) { rejected = true; }
        System.assertEquals(true, rejected);
    }

    @IsTest static void groupCreationRequiresOnboardingPermission() {
        Boolean rejected = false;
        User ordinaryUser = makeUser(false);
        System.runAs(ordinaryUser) {
            try { StaffGroupOnboardingController.createGroup('Test', null, 'Fixed Savings', 100, 'Weekly', ordinaryUser.Id); }
            catch (AuraHandledException expected) { rejected = true; }
        }
        System.assertEquals(true, rejected);
    }

    @IsTest static void invitationProvisioningSeamDoesNotCallEmailQueue() {
        AdasheMemberInvitationService.suppressEmailQueueableForTest = true;
        AdasheMemberInvitationService.testPortalBaseUrl = 'https://adashe.example.org/s';
        User admin = makeAdmin();
        Member__c member = new Member__c(Name='Invitation Test', Email__c='invite@example.org');
        System.runAs(new User(Id = UserInfo.getUserId())) { insert member; }

        Savings_Group__c invitationGroup = new Savings_Group__c(
            Name = 'Staff Invitation Authorization Group',
            Group_Type__c = 'Fixed Savings',
            Status__c = 'Active',
            Contribution_Amount__c = 1000,
            Frequency__c = 'Monthly',
            Platform_Administrator__c = admin.Id
        );
        insert invitationGroup;

        insert new Membership__c(
            Member__c = member.Id,
            Savings_Group__c = invitationGroup.Id,
            Status__c = 'Active',
            Join_Date__c = Date.today(),
            Rate_Snapshot__c = 0
        );

        Test.startTest();
        AdasheMemberInvitationService.InvitationResult result;
        System.runAs(admin) { result = AdasheMemberInvitationService.inviteMember(member.Id); }
        Test.stopTest();
        System.assertNotEquals(null, result.invitationId);
        System.assertEquals('Queued', result.emailDeliveryStatus);
        System.assertEquals(1, [SELECT count() FROM Member_Invitation__c WHERE Member__c=:member.Id AND Status__c='Pending']);
    }

    @IsTest static void matchingMemberCanJoinMultipleGroupsWithoutDuplicateMemberOrInvitation() {
        User staff = makeUser(true);
        Member__c existing = new Member__c(Name='Multi Group Member', Email__c='multi@example.org', User__c=staff.Id);
        System.runAs(staff) {
            insert existing;
            Id firstGroup = StaffGroupOnboardingController.createGroup('First Group', null, 'Fixed Savings', 250, 'Weekly', staff.Id);
            Id secondGroup = StaffGroupOnboardingController.createGroup('Second Group', null, 'Rotating', 500, 'Monthly', staff.Id);
            System.assertEquals(staff.Id, [
                SELECT Admin__c FROM Savings_Group__c WHERE Id = :firstGroup
            ].Admin__c, 'Staff group creation must persist the selected chairman in Admin__c.');
            String csv = 'First Name,Last Name,Email,Phone\nAda,Member,multi@example.org,08000000000';
            List<StaffGroupOnboardingController.PreviewRow> preview = StaffGroupOnboardingController.previewCsv(firstGroup, csv);
            System.assertEquals(true, preview[0].valid);
            System.assertEquals('Existing member', preview[0].outcome);
            StaffGroupOnboardingController.ImportResult first = StaffGroupOnboardingController.importCsv(firstGroup, csv);
            StaffGroupOnboardingController.ImportResult second = StaffGroupOnboardingController.importCsv(secondGroup, csv);
            System.assertEquals(1, first.membershipsCreated);
            System.assertEquals(0, first.membersCreated);
            System.assertEquals(0, first.invitationsQueued);
            System.assertEquals(1, second.membershipsCreated);
        }
        System.assertEquals(2, [SELECT count() FROM Membership__c WHERE Member__c=:existing.Id]);
        System.assertEquals(4, [SELECT count() FROM Group_Onboarding_Audit__c WHERE Requested_By__c=:staff.Id]);
    }

    @IsTest static void importsNewMemberCreatesMembershipAndQueuesOneInvitationIdempotently() {
        User staff = makeUser(true);
        AdasheMemberInvitationService.suppressEmailQueueableForTest = true;
        AdasheMemberInvitationService.testPortalBaseUrl = 'https://adashe.example.org/s';
        String csv = 'First Name,Last Name,Email,Phone\nNia,New,nianew@example.org,08011112222';
        Id groupId;
        StaffGroupOnboardingController.ImportResult first;
        StaffGroupOnboardingController.ImportResult repeated;
        System.runAs(staff) {
            groupId = StaffGroupOnboardingController.createGroup('New Member Group', null, 'Fixed Savings', 150, 'Weekly', staff.Id);
            first = StaffGroupOnboardingController.importCsv(groupId, csv);
            repeated = StaffGroupOnboardingController.importCsv(groupId, csv);
        }
        System.assertEquals(1, first.membersCreated);
        System.assertEquals(1, first.membershipsCreated);
        System.assertEquals(1, first.invitationsQueued);
        System.assertEquals(0, repeated.membershipsCreated);
        System.assertEquals(1, repeated.rowsRejected);
        System.assertEquals(1, [SELECT count() FROM Member__c WHERE Email__c='nianew@example.org']);
        System.assertEquals(1, [SELECT count() FROM Membership__c WHERE Savings_Group__c=:groupId]);
        System.assertEquals(1, [SELECT count() FROM Member_Invitation__c WHERE Email__c='nianew@example.org' AND Status__c='Pending']);
    }

    @IsTest static void staffCannotImportIntoAnotherUsersPrivateGroup() {
        User owner = makeUser(true);
        User otherStaff = makeUser(true);
        Id privateGroup;
        System.runAs(owner) {
            privateGroup = StaffGroupOnboardingController.createGroup('Private Staff Group', null, 'Fixed Savings', 100, 'Weekly', owner.Id);
        }
        Boolean rejected = false;
        System.runAs(otherStaff) {
            try { StaffGroupOnboardingController.previewCsv(privateGroup, 'First Name,Last Name,Email\nA,B,a@example.org'); }
            catch (AuraHandledException expected) { rejected = true; }
        }
        System.assertEquals(true, rejected, 'A user without group access must not use the importer against another staff member\'s group.');
    }

    private static User makeAdmin() {
        return [
            SELECT Id, Username
            FROM User
            WHERE Username = 'staff.invitation.admin@example.org'
            LIMIT 1
        ];
    }
    private static User makeUser(Boolean withPermission) {
        Profile p = [SELECT Id FROM Profile WHERE UserType='Standard' LIMIT 1];
        User u = new User(Alias='onboard', Email='onboard@example.org', EmailEncodingKey='UTF-8',
            LastName='Onboard', LanguageLocaleKey='en_US', LocaleSidKey='en_US',
            TimeZoneSidKey='Africa/Lagos', Username='onboard'+System.currentTimeMillis()+'@example.org', ProfileId=p.Id);
        insert u;
        if (withPermission) {
            PermissionSet ps = [SELECT Id FROM PermissionSet WHERE Name='Adashe_Group_Onboarding' LIMIT 1];
            insert new PermissionSetAssignment(AssigneeId=u.Id, PermissionSetId=ps.Id);
        }
        return u;
    }
}
