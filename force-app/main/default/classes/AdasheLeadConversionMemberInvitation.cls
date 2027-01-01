public without sharing class AdasheLeadConversionMemberInvitation {
    public class Request {
        @InvocableVariable(required=true)
        public Id leadId;
    }

    public class Result {
        @InvocableVariable public Id memberId;
        @InvocableVariable public Boolean memberCreated;
        @InvocableVariable public Boolean invitationSent;
        @InvocableVariable public String message;
    }

    @TestVisible private static String registrationUrlOverride;

    @InvocableMethod(
        label='Create Adashe Member and Send Portal Invitation'
        description='Creates or reuses the Member linked to a converted Lead Contact and emails the Experience Cloud self-registration URL.'
    )
    public static List<Result> processConvertedLeads(List<Request> requests) {
        List<Result> results = new List<Result>();
        if (requests == null || requests.isEmpty()) return results;

        Set<Id> leadIds = new Set<Id>();
        for (Request request : requests) {
            if (request != null && request.leadId != null) leadIds.add(request.leadId);
        }

        Map<Id, Lead> leadsById = new Map<Id, Lead>([
            SELECT Id, IsConverted, ConvertedContactId
            FROM Lead
            WHERE Id IN :leadIds
        ]);

        Set<Id> contactIds = new Set<Id>();
        for (Lead leadRecord : leadsById.values()) {
            if (leadRecord.IsConverted && leadRecord.ConvertedContactId != null) {
                contactIds.add(leadRecord.ConvertedContactId);
            }
        }

        Map<Id, Contact> contactsById = new Map<Id, Contact>();
        if (!contactIds.isEmpty()) {
            contactsById = new Map<Id, Contact>([
                SELECT Id, Name, FirstName, LastName, Email, Phone
                FROM Contact
                WHERE Id IN :contactIds
            ]);
        }

        Map<Id, List<Member__c>> membersByContactId = new Map<Id, List<Member__c>>();
        if (!contactIds.isEmpty()) {
            for (Member__c member : [
                SELECT Id, Name, Contact__c, Email__c, Phone__c,
                       Invitation_Status__c, Portal_Registration_Status__c
                FROM Member__c
                WHERE Contact__c IN :contactIds
            ]) {
                if (!membersByContactId.containsKey(member.Contact__c)) {
                    membersByContactId.put(member.Contact__c, new List<Member__c>());
                }
                membersByContactId.get(member.Contact__c).add(member);
            }
        }

        String registrationUrl = getRegistrationUrl();
        List<Member__c> membersToInsert = new List<Member__c>();
        Map<Id, Member__c> memberByContactId = new Map<Id, Member__c>();
        Map<Id, Result> resultByContactId = new Map<Id, Result>();

        for (Request request : requests) {
            Result result = new Result();
            result.memberCreated = false;
            result.invitationSent = false;
            results.add(result);

            Lead leadRecord = request == null ? null : leadsById.get(request.leadId);
            if (leadRecord == null || !leadRecord.IsConverted || leadRecord.ConvertedContactId == null) {
                result.message = 'The Lead is not converted or has no converted Contact.';
                continue;
            }

            Id contactId = leadRecord.ConvertedContactId;
            Contact contactRecord = contactsById.get(contactId);
            if (contactRecord == null) {
                result.message = 'The converted Contact could not be found.';
                continue;
            }

            List<Member__c> existingMembers = membersByContactId.get(contactId);
            if (existingMembers != null && existingMembers.size() > 1) {
                result.message = 'More than one Member is already linked to this Contact. No invitation was sent; resolve the duplicate records first.';
                continue;
            }

            Member__c member;
            if (existingMembers != null && !existingMembers.isEmpty()) {
                member = existingMembers[0];
                member.Name = truncateMemberName(contactRecord.Name);
                member.Email__c = contactRecord.Email;
                member.Phone__c = contactRecord.Phone;
            } else if (memberByContactId.containsKey(contactId)) {
                member = memberByContactId.get(contactId);
            } else {
                member = new Member__c(
                    Name = truncateMemberName(contactRecord.Name),
                    Contact__c = contactRecord.Id,
                    Email__c = contactRecord.Email,
                    Phone__c = contactRecord.Phone,
                    Invitation_Status__c = 'Not Sent',
                    Portal_Registration_Status__c = 'Pending'
                );
                membersToInsert.add(member);
                memberByContactId.put(contactId, member);
            }
            resultByContactId.put(contactId, result);
        }

        if (!membersToInsert.isEmpty()) {
            insert membersToInsert;
            for (Id contactId : memberByContactId.keySet()) {
                Result result = resultByContactId.get(contactId);
                if (result != null) {
                    result.memberId = memberByContactId.get(contactId).Id;
                    result.memberCreated = true;
                }
            }
        }

        List<Member__c> membersToUpdate = new List<Member__c>();
        List<Messaging.SingleEmailMessage> emails = new List<Messaging.SingleEmailMessage>();
        List<Member__c> emailMembers = new List<Member__c>();

        for (Id contactId : resultByContactId.keySet()) {
            Result result = resultByContactId.get(contactId);
            Contact contactRecord = contactsById.get(contactId);
            Member__c member;
            if (memberByContactId.containsKey(contactId)) {
                member = memberByContactId.get(contactId);
            } else {
                member = membersByContactId.get(contactId)[0];
                result.memberId = member.Id;
            }

            if (member.Invitation_Status__c == 'Sent' ||
                member.Portal_Registration_Status__c == 'Registered') {
                result.invitationSent = member.Invitation_Status__c == 'Sent';
                result.message = 'Member already exists and an invitation has already been sent, or registration is complete. No duplicate email was sent.';
                continue;
            }

            if (String.isBlank(contactRecord.Email)) {
                member.Invitation_Status__c = 'Failed';
                member.Portal_Registration_Status__c = 'Invitation Failed';
                result.message = 'Member created, but the converted Contact has no email address.';
                membersToUpdate.add(member);
                continue;
            }
            if (String.isBlank(registrationUrl)) {
                member.Invitation_Status__c = 'Failed';
                member.Portal_Registration_Status__c = 'Invitation Failed';
                result.message = 'Member created, but the Adashe Experience Cloud self-registration URL could not be resolved.';
                membersToUpdate.add(member);
                continue;
            }

            Messaging.SingleEmailMessage email = new Messaging.SingleEmailMessage();
            email.setToAddresses(new String[] { contactRecord.Email });
            email.setSubject('Your Adashe portal registration');
            email.setSaveAsActivity(false);
            email.setHtmlBody(
                '<p>Hello ' + escapeHtml(contactRecord.FirstName == null ? contactRecord.Name : contactRecord.FirstName) + ',</p>' +
                '<p>Your Adashe enquiry has been approved for onboarding. Your Adashe member profile has been prepared.</p>' +
                '<p>To complete your portal registration and set up access, use the link below:</p>' +
                '<p><a href="' + registrationUrl.escapeHtml4() + '">Complete Adashe registration</a></p>' +
                '<p>If you were not expecting this invitation, you can ignore this email.</p>' +
                '<p>Regards,<br/>Adashe Team</p>'
            );
            emails.add(email);
            emailMembers.add(member);
            result.message = 'Member record prepared. Portal invitation email queued.';
        }

        if (!membersToUpdate.isEmpty()) update membersToUpdate;

        if (!emails.isEmpty()) {
            Messaging.SendEmailResult[] sendResults = Messaging.sendEmail(emails, false);
            for (Integer i = 0; i < sendResults.size(); i++) {
                Member__c member = emailMembers[i];
                Result result = resultByContactId.get(member.Contact__c);
                if (sendResults[i].isSuccess()) {
                    member.Invitation_Status__c = 'Sent';
                    member.Portal_Registration_Status__c = 'Invited';
                    result.invitationSent = true;
                    result.message = 'Member created or reused and portal invitation sent.';
                } else {
                    member.Invitation_Status__c = 'Failed';
                    member.Portal_Registration_Status__c = 'Invitation Failed';
                    result.message = 'Member created, but the invitation email could not be sent: ' +
                        sendResults[i].getErrors()[0].getMessage();
                }
            }
            update emailMembers;
        }

        return results;
    }

    private static String getRegistrationUrl() {
        if (Test.isRunningTest() && !String.isBlank(registrationUrlOverride)) {
            return registrationUrlOverride;
        }
        List<SObject> sites = Database.query('SELECT Id FROM Network WHERE Name = \'Adashe\' LIMIT 1');
        if (sites.isEmpty()) return null;
        return System.Network.getSelfRegUrl(String.valueOf(sites[0].get('Id')));
    }

    private static String truncateMemberName(String value) {
        if (value == null) return 'Adashe Member';
        return value.length() > 80 ? value.substring(0, 80) : value;
    }

    private static String escapeHtml(String value) {
        if (value == null) return '';
        return value.escapeHtml4();
    }
}