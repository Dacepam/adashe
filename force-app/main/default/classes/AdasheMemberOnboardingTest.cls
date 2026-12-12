@IsTest
private class AdasheMemberOnboardingTest {
    @IsTest
    static void tokenIsRandomUrlSafeAndHashed() {
        String first = AdasheMemberInvitationService.generateToken();
        String second = AdasheMemberInvitationService.generateToken();
        System.assertNotEquals(first, second);
        System.assert(first.length() >= 40);
        System.assert(!first.contains('+'));
        System.assert(!first.contains('/'));
        System.assert(!first.contains('='));
        String digest = AdasheMemberInvitationService.hashToken(first);
        System.assertEquals(64, digest.length());
        System.assertNotEquals(first, digest);
        System.assertEquals(digest, AdasheMemberInvitationService.hashToken(first));
    }

    @IsTest
    static void registrationRejectsMissingInvitation() {
        Boolean blankRejected = false;
        try {
            AdasheMemberOnboardingController.validateInvitation(null);
        } catch (AuraHandledException expected) {
            blankRejected = true;
        }
        System.assertEquals(true, blankRejected);

        Boolean unknownRejected = false;
        try {
            AdasheMemberOnboardingController.registerMember(
                'not-a-real-token', 'Test', 'Member', 'member@example.test',
                'LongPassword!123', 'LongPassword!123'
            );
        } catch (AuraHandledException expected) {
            unknownRejected = true;
        }
        System.assertEquals(true, unknownRejected);
    }

    @IsTest
    static void registrationRejectsPasswordMismatchBeforeProvisioning() {
        Boolean mismatchRejected = false;
        try {
            AdasheMemberOnboardingController.registerMember(
                'any-token', 'Test', 'Member', 'member@example.test',
                'LongPassword!123', 'DifferentPassword!123'
            );
        } catch (AuraHandledException expected) {
            mismatchRejected = true;
        }
        System.assertEquals(true, mismatchRejected);
    }

    @IsTest
    static void validInvitationReturnsOnlyItsRegisteredEmail() {
        Member__c member = new Member__c(
            Name = 'Valid Invitation Member',
            Email__c = 'valid.invite@example.test'
        );
        insert member;
        String token = AdasheMemberInvitationService.generateToken();
        insert new Member_Invitation__c(
            Member__c = member.Id,
            Email__c = 'valid.invite@example.test',
            Token_Hash__c = AdasheMemberInvitationService.hashToken(token),
            Expires_At__c = System.now().addDays(1),
            Status__c = 'Pending'
        );
        System.assertEquals(
            'valid.invite@example.test',
            AdasheMemberOnboardingController.validateInvitation(token)
        );
    }

    @IsTest
    static void expiredAndRedeemedInvitationsAreRejected() {
        Member__c member = new Member__c(
            Name = 'Expired Invitation Member',
            Email__c = 'expired.invite@example.test'
        );
        insert member;
        String token = AdasheMemberInvitationService.generateToken();
        Member_Invitation__c invitation = new Member_Invitation__c(
            Member__c = member.Id,
            Email__c = 'expired.invite@example.test',
            Token_Hash__c = AdasheMemberInvitationService.hashToken(token),
            Expires_At__c = System.now().addDays(-1),
            Status__c = 'Pending'
        );
        insert invitation;
        try {
            AdasheMemberOnboardingController.validateInvitation(token);
            System.assert(false, 'Expired invitations must be rejected.');
        } catch (AuraHandledException expected) {
            System.assert(true);
        }
        invitation.Expires_At__c = System.now().addDays(1);
        invitation.Status__c = 'Redeemed';
        update invitation;
        try {
            AdasheMemberOnboardingController.validateInvitation(token);
            System.assert(false, 'Redeemed invitations must be rejected.');
        } catch (AuraHandledException expected) {
            System.assert(true);
        }
    }

    @IsTest
    static void validInvitationCreatesAndLinksContactAndRedeemsToken() {
        Account portalAccount = new Account(Name = 'Adashe Portal Test Account');
        insert portalAccount;

        Profile standardProfile = [SELECT Id FROM Profile WHERE Name = 'Standard User' LIMIT 1];
        User testUser = new User(
            ProfileId = standardProfile.Id,
            Username = 'portal-test-' + String.valueOf(DateTime.now().getTime()) + '-' +
                String.valueOf(Crypto.getRandomInteger()).replace('-', '') + '@example.test',
            Email = 'portal.test@example.test',
            LastName = 'Portal',
            Alias = 'portal',
            TimeZoneSidKey = 'Africa/Lagos',
            LocaleSidKey = 'en_US',
            EmailEncodingKey = 'UTF-8',
            LanguageLocaleKey = 'en_US'
        );
        insert testUser;

        Member__c member = new Member__c(
            Name = 'Onboarding Success Member',
            Email__c = 'success@example.test'
        );
        insert member;
        String token = AdasheMemberInvitationService.generateToken();
        Member_Invitation__c invitation = new Member_Invitation__c(
            Member__c = member.Id,
            Email__c = 'success@example.test',
            Token_Hash__c = AdasheMemberInvitationService.hashToken(token),
            Expires_At__c = System.now().addDays(1),
            Status__c = 'Pending'
        );
        insert invitation;

        AdasheMemberOnboardingController.testPortalAccountId = (String) portalAccount.Id;
        AdasheMemberOnboardingController.testPortalProfileId = (String) standardProfile.Id;
        AdasheMemberOnboardingController.testProvisionedUserId = testUser.Id;
        Test.startTest();
        AdasheMemberOnboardingController.RegistrationResult result =
            registerAndAssertSuccess(
                token, 'Portal', 'Member', 'SUCCESS@example.test',
                'LongPassword!123', 'LongPassword!123',
                'validInvitationCreatesAndLinksContactAndRedeemsToken'
            );
        Test.stopTest();

        Member__c updatedMember = [
            SELECT User__c, Contact__c FROM Member__c WHERE Id = :member.Id
        ];
        Contact linkedContact = [
            SELECT Id, AccountId, Email, FirstName, LastName
            FROM Contact WHERE Id = :updatedMember.Contact__c
        ];
        Member_Invitation__c updatedInvitation = [
            SELECT Status__c, Redeemed_User__c, Redeemed_At__c
            FROM Member_Invitation__c WHERE Id = :invitation.Id
        ];
        System.assertEquals(true, result.success);
        System.assertEquals(testUser.Id, updatedMember.User__c);
        System.assertNotEquals(null, updatedMember.Contact__c);
        System.assertEquals(portalAccount.Id, linkedContact.AccountId);
        System.assertEquals('success@example.test', linkedContact.Email);
        System.assertEquals('Portal', linkedContact.FirstName);
        System.assertEquals('Member', linkedContact.LastName);
        System.assertEquals('Redeemed', updatedInvitation.Status__c);
        System.assertEquals(testUser.Id, updatedInvitation.Redeemed_User__c);
        System.assertNotEquals(null, updatedInvitation.Redeemed_At__c);

        Boolean reuseRejected = false;
        try {
            AdasheMemberOnboardingController.registerMember(
                token, 'Portal', 'Member', 'success@example.test',
                'LongPassword!123', 'LongPassword!123'
            );
        } catch (AuraHandledException expected) {
            reuseRejected = true;
        }
        System.assertEquals(true, reuseRejected, 'A redeemed invitation must not be reusable.');
    }

    @IsTest
    static void registrationReusesMatchingPortalContact() {
        Account portalAccount = new Account(Name = 'Adashe Portal Reuse Test Account');
        insert portalAccount;
        Contact existingContact = new Contact(
            AccountId = portalAccount.Id,
            FirstName = 'Existing',
            LastName = 'Contact',
            Email = 'reuse@example.test'
        );
        insert existingContact;

        Profile standardProfile = [SELECT Id FROM Profile WHERE Name = 'Standard User' LIMIT 1];
        User testUser = new User(
            ProfileId = standardProfile.Id,
            Username = 'portal-reuse-' + String.valueOf(DateTime.now().getTime()) + '-' +
                String.valueOf(Crypto.getRandomInteger()).replace('-', '') + '@example.test',
            Email = 'portal.reuse@example.test',
            LastName = 'Portal',
            Alias = 'reuse',
            TimeZoneSidKey = 'Africa/Lagos',
            LocaleSidKey = 'en_US',
            EmailEncodingKey = 'UTF-8',
            LanguageLocaleKey = 'en_US'
        );
        insert testUser;

        Member__c member = new Member__c(
            Name = 'Contact Reuse Member',
            Email__c = 'reuse@example.test'
        );
        insert member;
        String token = AdasheMemberInvitationService.generateToken();
        Member_Invitation__c invitation = new Member_Invitation__c(
            Member__c = member.Id,
            Email__c = 'reuse@example.test',
            Token_Hash__c = AdasheMemberInvitationService.hashToken(token),
            Expires_At__c = System.now().addDays(1),
            Status__c = 'Pending'
        );
        insert invitation;

        AdasheMemberOnboardingController.testPortalAccountId = (String) portalAccount.Id;
        AdasheMemberOnboardingController.testPortalProfileId = (String) standardProfile.Id;
        AdasheMemberOnboardingController.testProvisionedUserId = testUser.Id;
        AdasheMemberOnboardingController.RegistrationResult result =
            registerAndAssertSuccess(
                token, 'Updated', 'Contact', 'reuse@example.test',
                'LongPassword!123', 'LongPassword!123',
                'registrationReusesMatchingPortalContact'
            );

        Member__c updatedMember = [
            SELECT Contact__c, User__c FROM Member__c WHERE Id = :member.Id
        ];
        Contact reusedContact = [
            SELECT Id, FirstName, LastName, AccountId
            FROM Contact WHERE Id = :existingContact.Id
        ];
        System.assertEquals(true, result.success);
        System.assertEquals(existingContact.Id, updatedMember.Contact__c);
        System.assertEquals(testUser.Id, updatedMember.User__c);
        System.assertEquals(portalAccount.Id, reusedContact.AccountId);
        System.assertEquals('Updated', reusedContact.FirstName);
        System.assertEquals('Contact', reusedContact.LastName);
    }

    @IsTest
    static void invitationCannotBeRedeemedForDifferentEmail() {
        Member__c member = new Member__c(
            Name = 'Email Binding Member',
            Email__c = 'correct@example.test'
        );
        insert member;
        String token = AdasheMemberInvitationService.generateToken();
        insert new Member_Invitation__c(
            Member__c = member.Id,
            Email__c = 'correct@example.test',
            Token_Hash__c = AdasheMemberInvitationService.hashToken(token),
            Expires_At__c = System.now().addDays(1),
            Status__c = 'Pending'
        );
        try {
            AdasheMemberOnboardingController.registerMember(
                token, 'Wrong', 'Person', 'wrong@example.test',
                'LongPassword!123', 'LongPassword!123'
            );
            System.assert(false, 'The email must match the invitation.');
        } catch (AuraHandledException expected) {
            System.assert(true);
        }
    }

    @IsTest
    static void invitationIssuanceRequiresPlatformPermission() {
        Member__c member = new Member__c(
            Name = 'Invitation Test Member',
            Email__c = 'invite@example.test'
        );
        insert member;

        Profile standardProfile = [SELECT Id FROM Profile WHERE Name = 'Standard User' LIMIT 1];
        User ordinaryUser = new User(
            ProfileId = standardProfile.Id,
            Username = 'onboarding-test-' + String.valueOf(DateTime.now().getTime()) + '-' +
                String.valueOf(Crypto.getRandomInteger()).replace('-', '') + '@example.test',
            Email = 'ordinary@example.test',
            LastName = 'Ordinary',
            Alias = 'ordinary',
            TimeZoneSidKey = 'Africa/Lagos',
            LocaleSidKey = 'en_US',
            EmailEncodingKey = 'UTF-8',
            LanguageLocaleKey = 'en_US'
        );
        insert ordinaryUser;
        System.runAs(ordinaryUser) {
            try {
                AdasheMemberInvitationService.inviteMember(member.Id);
                System.assert(false, 'A non-platform-admin must not issue invitations.');
            } catch (AuraHandledException expected) {
                System.assert(true, 'Non-platform-admin invitation was rejected.');
            }
        }
    }

    /**
     * Keeps the production-facing AuraHandledException generic while surfacing
     * the controller's captured root exception in Apex test output.
     */
    private static AdasheMemberOnboardingController.RegistrationResult registerAndAssertSuccess(
        String token, String firstName, String lastName, String email,
        String password, String confirmPassword, String testName
    ) {
        try {
            return AdasheMemberOnboardingController.registerMember(
                token, firstName, lastName, email, password, confirmPassword
            );
        } catch (Exception ex) {
            String diagnostic = AdasheMemberOnboardingController.lastRegistrationError;
            if (String.isBlank(diagnostic)) {
                diagnostic = ex.getTypeName() + ': ' + ex.getMessage();
            }
            System.assert(false,
                testName + ' failed inside registerMember. Root cause: ' + diagnostic
            );
            return null;
        }
    }
}