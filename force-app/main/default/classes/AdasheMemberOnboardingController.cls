public without sharing class AdasheMemberOnboardingController {
    @TestVisible private static String testPortalAccountId;
    @TestVisible private static String testPortalProfileId;
    @TestVisible private static Id testProvisionedUserId;
    @TestVisible private static String lastRegistrationError;

    public class RegistrationResult {
        @AuraEnabled public Boolean success { get; set; }
        @AuraEnabled public String message { get; set; }
    }

    @AuraEnabled
    public static String validateInvitation(String token) {
        if (String.isBlank(token)) {
            throw new AuraHandledException('An invitation code is required.');
        }
        return findValidInvitation(token).Email__c;
    }

    @AuraEnabled
    public static RegistrationResult registerMember(
        String token, String firstName, String lastName, String email,
        String password, String confirmPassword
    ) {
        lastRegistrationError = null;
        Savepoint savepoint = Database.setSavepoint();
        try {
            if (String.isBlank(firstName) || String.isBlank(lastName) ||
                String.isBlank(email) || String.isBlank(password)) {
                throw new AuraHandledException('Complete all required fields.');
            }
            if (password != confirmPassword) {
                throw new AuraHandledException('The passwords do not match.');
            }
            if (password.length() < 12) {
                throw new AuraHandledException('Choose a password with at least 12 characters.');
            }

            String normalizedEmail = email.trim().toLowerCase();
            Member_Invitation__c invitation = findValidInvitation(token);
            if (invitation.Email__c != normalizedEmail) {
                throw new AuraHandledException('The email address does not match this invitation.');
            }

            // Keep the lock order consistent with invitation issuance: Member, then Invitation.
            Member__c member = [
                SELECT Id, Name, Email__c, User__c, Contact__c
                FROM Member__c WHERE Id = :invitation.Member__c WITH SYSTEM_MODE LIMIT 1 FOR UPDATE
            ];
            invitation = [
                SELECT Id, Member__c, Email__c, Token_Hash__c, Expires_At__c,
                       Status__c, Redeemed_User__c, Redeemed_At__c
                FROM Member_Invitation__c WHERE Id = :invitation.Id WITH SYSTEM_MODE LIMIT 1 FOR UPDATE
            ];

            if (invitation.Status__c != 'Pending' || invitation.Expires_At__c <= System.now()) {
                throw new AuraHandledException('This invitation is invalid, expired or has already been used.');
            }
            if (member.User__c != null) {
                throw new AuraHandledException('This Adashe member already has a portal login.');
            }
            if (String.isBlank(member.Email__c) ||
                member.Email__c.trim().toLowerCase() != normalizedEmail) {
                throw new AuraHandledException('The member email has changed. Ask an administrator to issue a new invitation.');
            }

            Portal_Onboarding_Settings__mdt settings =
                Portal_Onboarding_Settings__mdt.getInstance('Default');
            String portalAccountId = settings == null ? null : settings.Portal_Account_Id__c;
            String portalProfileId = settings == null ? null : settings.Portal_Profile_Id__c;
            if (Test.isRunningTest()) {
                if (!String.isBlank(testPortalAccountId)) portalAccountId = testPortalAccountId;
                if (!String.isBlank(testPortalProfileId)) portalProfileId = testPortalProfileId;
            }
            if (String.isBlank(portalAccountId) ||
                !Pattern.matches('001[0-9A-Za-z]{12}([0-9A-Za-z]{3})?', portalAccountId) ||
                String.isBlank(portalProfileId) ||
                !Pattern.matches('00e[0-9A-Za-z]{12}([0-9A-Za-z]{3})?', portalProfileId)) {
                throw new AuraHandledException('Portal onboarding is missing a valid Account or external-user Profile ID. Please contact the Adashe administrator.');
            }

            Id accountId = (Id) portalAccountId;
            Id profileId = (Id) portalProfileId;
            Account portalAccount = [
                SELECT Id, Owner.UserRoleId FROM Account WHERE Id = :accountId WITH SYSTEM_MODE LIMIT 1
            ];
            if (!Test.isRunningTest() && portalAccount.Owner.UserRoleId == null) {
                throw new AuraHandledException('The portal Account owner must be assigned a Salesforce role before member registration can proceed.');
            }

            if (!Test.isRunningTest() || testProvisionedUserId == null) {
                Profile selectedProfile = [
                    SELECT Id, UserType FROM Profile WHERE Id = :profileId WITH SYSTEM_MODE LIMIT 1
                ];
                if (selectedProfile.UserType == 'Standard') {
                    throw new AuraHandledException('The configured Profile is an internal Salesforce profile. Select an external-user Profile enabled for the Adashe site.');
                }
            }

            Contact memberContact = resolveMemberContact(
                member, accountId, firstName.trim(), lastName.trim(), normalizedEmail
            );

            User portalUser = new User(
                ProfileId = profileId,
                ContactId = memberContact.Id,
                Username = normalizedEmail,
                Email = normalizedEmail,
                FirstName = firstName.trim(),
                LastName = lastName.trim(),
                CommunityNickname = buildNickname(firstName, lastName),
                Alias = buildAlias(firstName, lastName),
                EmailEncodingKey = 'UTF-8',
                LanguageLocaleKey = 'en_US',
                LocaleSidKey = 'en_US',
                TimeZoneSidKey = 'Africa/Lagos'
            );

            Id userId;
            if (Test.isRunningTest() && testProvisionedUserId != null) {
                // Unit tests isolate the invitation/contact transaction from org-specific external licensing.
                userId = testProvisionedUserId;
            } else {
                Site.validatePassword(portalUser, password, confirmPassword);
                Database.SaveResult userInsert = Database.insert(
                    portalUser, true, AccessLevel.SYSTEM_MODE
                );
                if (!userInsert.isSuccess()) {
                    throw new AuraHandledException('Salesforce could not create the portal login: ' +
                        userInsert.getErrors()[0].getMessage());
                }
                userId = userInsert.getId();
                System.setPassword(userId, password);
            }

            member.Contact__c = memberContact.Id;
            member.User__c = userId;
            Database.update(member, true, AccessLevel.SYSTEM_MODE);

            invitation.Status__c = 'Redeemed';
            invitation.Redeemed_At__c = System.now();
            invitation.Redeemed_User__c = userId;
            Database.update(invitation, true, AccessLevel.SYSTEM_MODE);

            RegistrationResult result = new RegistrationResult();
            result.success = true;
            result.message = 'Your Adashe portal account has been created. You can now sign in.';
            return result;
        } catch (Exception ex) {
            Database.rollback(savepoint);
            if (Test.isRunningTest()) {
                lastRegistrationError = ex.getTypeName() + ': ' + ex.getMessage();
            }
            if (ex instanceof AuraHandledException) {
                throw (AuraHandledException) ex;
            }
            throw new AuraHandledException('Registration could not be completed. Please contact the Adashe administrator.');
        }
    }

    private static Contact resolveMemberContact(
        Member__c member, Id accountId, String firstName, String lastName, String normalizedEmail
    ) {
        Contact memberContact;
        if (member.Contact__c != null) {
            List<Contact> linkedContacts = [
                SELECT Id, AccountId, Email, FirstName, LastName
                FROM Contact WHERE Id = :member.Contact__c WITH SYSTEM_MODE LIMIT 1
            ];
            if (linkedContacts.isEmpty()) {
                throw new AuraHandledException('The Contact linked to this Adashe member no longer exists.');
            }
            memberContact = linkedContacts[0];
            if (memberContact.AccountId != accountId || memberContact.Email == null ||
                memberContact.Email.trim().toLowerCase() != normalizedEmail) {
                throw new AuraHandledException('The member Contact is not associated with the configured portal Account and invited email.');
            }
        } else {
            List<Contact> matches = [
                SELECT Id, AccountId, Email, FirstName, LastName
                FROM Contact WHERE AccountId = :accountId AND Email = :normalizedEmail WITH SYSTEM_MODE LIMIT 2
            ];
            if (matches.size() > 1) {
                throw new AuraHandledException('More than one portal Contact uses this email. Ask an administrator to resolve the duplicate.');
            }
            if (matches.size() == 1) {
                memberContact = matches[0];
            } else {
                memberContact = new Contact(
                    AccountId = accountId, FirstName = firstName,
                    LastName = lastName, Email = normalizedEmail
                );
                Database.SaveResult contactInsert = Database.insert(
                    memberContact, true, AccessLevel.SYSTEM_MODE
                );
                if (!contactInsert.isSuccess()) {
                    throw new AuraHandledException('Salesforce could not create the member Contact: ' +
                        contactInsert.getErrors()[0].getMessage());
                }
                memberContact.Id = contactInsert.getId();
            }
        }

        List<User> existingUsers = [
            SELECT Id FROM User WHERE ContactId = :memberContact.Id WITH SYSTEM_MODE LIMIT 1
        ];
        if (!existingUsers.isEmpty()) {
            throw new AuraHandledException('This Contact is already associated with a Salesforce login.');
        }

        if (memberContact.FirstName != firstName || memberContact.LastName != lastName) {
            memberContact.FirstName = firstName;
            memberContact.LastName = lastName;
            Database.update(memberContact, true, AccessLevel.SYSTEM_MODE);
        }
        return memberContact;
    }

    private static Member_Invitation__c findValidInvitation(String token) {
        if (String.isBlank(token) || token.length() > 256) {
            throw new AuraHandledException('This invitation is invalid or has expired.');
        }
        String hashValue = AdasheMemberInvitationService.hashToken(token);
        List<Member_Invitation__c> matches = [
            SELECT Id, Member__c, Email__c, Token_Hash__c, Expires_At__c, Status__c
            FROM Member_Invitation__c WHERE Token_Hash__c = :hashValue WITH SYSTEM_MODE LIMIT 1
        ];
        if (matches.isEmpty()) {
            throw new AuraHandledException('This invitation is invalid or has expired.');
        }
        Member_Invitation__c invitation = matches[0];
        if (invitation.Status__c != 'Pending' || invitation.Expires_At__c <= System.now()) {
            throw new AuraHandledException('This invitation is invalid, expired or has already been used.');
        }
        return invitation;
    }

    private static String buildNickname(String firstName, String lastName) {
        String baseValue = ((firstName == null ? '' : firstName) +
            (lastName == null ? '' : lastName)).replaceAll('[^A-Za-z0-9]', '');
        if (baseValue.length() > 20) baseValue = baseValue.substring(0, 20);
        String suffix = String.valueOf(Math.abs(Crypto.getRandomInteger()));
        if (suffix.length() > 8) suffix = suffix.substring(0, 8);
        return baseValue + suffix;
    }

    private static String buildAlias(String firstName, String lastName) {
        String value = ((firstName == null ? '' : firstName) +
            (lastName == null ? '' : lastName)).replaceAll('[^A-Za-z0-9]', '');
        if (value.length() > 8) value = value.substring(0, 8);
        while (value.length() < 2) value += 'a';
        return value;
    }
}