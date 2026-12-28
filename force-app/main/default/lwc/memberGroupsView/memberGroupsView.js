import { LightningElement, wire } from 'lwc';
import getMyGroups from '@salesforce/apex/MemberExperienceController.getMyGroups';

export default class MemberGroupsView extends LightningElement {
    groups = [];
    loading = true;
    error;

    @wire(getMyGroups)
    wiredGroups({ data, error }) {
        this.loading = false;
        if (data) {
            this.groups = data.map(row => ({ ...row, noActiveCycle: !row.activeCycleName }));
            this.error = undefined;
        } else if (error) {
            this.groups = [];
            this.error = error?.body?.message || error?.message || 'Unable to load your group memberships.';
        }
    }

    get hasGroups() { return this.groups.length > 0; }
    get showEmpty() { return !this.loading && !this.error && this.groups.length === 0; }
}