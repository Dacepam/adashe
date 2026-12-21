trigger PlatformAdministratorUserTrigger on User (after update) {
    Set<Id> deactivatedUserIds = new Set<Id>();
    for (User currentUser : Trigger.new) {
        User priorUser = Trigger.oldMap.get(currentUser.Id);
        if (priorUser.IsActive && !currentUser.IsActive) {
            deactivatedUserIds.add(currentUser.Id);
        }
    }
    if (!deactivatedUserIds.isEmpty()) {
        SavingsGroupAdministratorDeactivationHandler.clearAssignments(
            deactivatedUserIds
        );
    }
}