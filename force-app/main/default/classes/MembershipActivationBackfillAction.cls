public without sharing class MembershipActivationBackfillAction {

    public class Request {
        @InvocableVariable(required=true)
        public Id membershipId;

        @InvocableVariable(required=true)
        public Date verifiedActivationDate;

        @InvocableVariable(required=true)
        public String reason;
    }

    public class Result {
        @InvocableVariable
        public Boolean success;

        @InvocableVariable
        public String message;
    }

    @InvocableMethod(
        label='Backfill Verified Membership Activation Date'
    )
    public static List<Result> backfill(List<Request> requests) {

        Boolean platformAdmin =
            FeatureManagement.checkPermission('Adashe_Platform_Admin');
        Boolean platformSuperAdmin = isAuthorizedPlatformSuperAdmin();
        if (!platformAdmin && !platformSuperAdmin) {
            throw new AuraHandledException(
                'Adashe Platform Admin permission is required.'
            );
        }

        List<Result> results = new List<Result>();

        if (requests == null || requests.isEmpty()) {
            return results;
        }

        Set<Id> membershipIds = new Set<Id>();

        for (Request request : requests) {
            if (request != null && request.membershipId != null) {
                membershipIds.add(request.membershipId);
            }
        }

        Map<Id, Membership__c> memberships =
            new Map<Id, Membership__c>([
                SELECT Id, Savings_Group__c, Status__c, Activation_Date__c
                FROM Membership__c
                WHERE Id IN :membershipIds
                WITH SYSTEM_MODE
                FOR UPDATE
            ]);

        Set<Id> validIds = new Set<Id>();
        Map<Id, Request> requestsById = new Map<Id, Request>();

        for (Request request : requests) {
            String errorMessage;

            if (request == null || request.membershipId == null) {
                errorMessage = 'Membership is required.';

            } else if (request.verifiedActivationDate == null
                || request.verifiedActivationDate > Date.today()) {
                errorMessage =
                    'A valid verified historical date on or before today is required.';

            } else if (String.isBlank(request.reason)) {
                errorMessage = 'A backfill reason is required.';

            } else if (request.reason.length() > 255) {
                errorMessage = 'The backfill reason must be 255 characters or fewer.';

            } else if (!memberships.containsKey(request.membershipId)) {
                errorMessage = 'Membership was not found.';

            } else if (!platformSuperAdmin &&
                !isAuthorizedForGroup(
                    memberships.get(request.membershipId).Savings_Group__c
                )) {
                errorMessage = 'You are not authorized to backfill activation dates for this group.';

            } else if (
                memberships.get(request.membershipId).Status__c != 'Active'
            ) {
                errorMessage = 'Membership must be Active.';

            } else if (
                memberships.get(request.membershipId).Activation_Date__c
                    != null
                || validIds.contains(request.membershipId)
            ) {
                errorMessage =
                    'Membership already has an activation date or is duplicated in this request.';
            }

            Result result = new Result();
            result.success = errorMessage == null;
            result.message = errorMessage == null
                ? 'Backfill accepted.'
                : errorMessage;

            results.add(result);

            if (errorMessage == null) {
                validIds.add(request.membershipId);
                requestsById.put(request.membershipId, request);
            }
        }

        if (validIds.isEmpty()) {
            return results;
        }

        List<Membership__c> updates =
            new List<Membership__c>();

        List<Membership_Activation_Audit__c> audits =
            new List<Membership_Activation_Audit__c>();

        Map<Id, Date> authorizedDates = new Map<Id, Date>();

        for (Id membershipId : validIds) {
            Request request = requestsById.get(membershipId);

            updates.add(new Membership__c(
                Id = membershipId,
                Activation_Date__c = request.verifiedActivationDate
            ));

            audits.add(new Membership_Activation_Audit__c(
                Membership__c = membershipId,
                Verified_Date__c = request.verifiedActivationDate,
                Reason__c = request.reason,
                Administrator__c = UserInfo.getUserId()
            ));

            authorizedDates.put(
                membershipId,
                request.verifiedActivationDate
            );
        }

        Savepoint savepoint = Database.setSavepoint();

        try {
            MembershipActivationHandler.beginVerifiedBackfill(
                authorizedDates
            );

            update updates;
            insert audits;

        } catch (Exception e) {
            Database.rollback(savepoint);

            throw new AuraHandledException(
                'Backfill rolled back: ' + e.getMessage()
            );

        } finally {
            MembershipActivationHandler.clearVerifiedBackfill();
            Database.releaseSavepoint(savepoint);
        }

        return results;
    }
    
    private static Boolean isAuthorizedPlatformSuperAdmin() {
        if (!FeatureManagement.checkPermission('Adashe_Platform_Super_Admin')) {
            return false;
        }
        List<User> currentUsers = [
            SELECT IsActive, UserType
            FROM User
            WHERE Id = :UserInfo.getUserId()
            WITH SYSTEM_MODE
            LIMIT 1
        ];
        return !currentUsers.isEmpty() &&
            currentUsers[0].IsActive &&
            currentUsers[0].UserType == 'Standard';
    }

    private static Boolean isAuthorizedForGroup(Id groupId) {
        try {
            GroupOperationAuthorization.requireAdministrator(groupId);
            return true;
        } catch (AuraHandledException unauthorized) {
            return false;
        }
    }
}
