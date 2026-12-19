import { LightningElement } from 'lwc';
import isGuest from '@salesforce/user/isGuest';
import getMemberDashboard from '@salesforce/apex/PortalDashboardController.getMemberDashboard';
import getChairmanOverview from '@salesforce/apex/PortalDashboardController.getChairmanOverview';

export default class AdasheHome extends LightningElement {
    isGuest = isGuest;
    loading = !isGuest;
    memberAvailable = false;
    chairmanAvailable = false;
    error;

    connectedCallback() {
        if (this.isGuest) return;
        Promise.allSettled([getMemberDashboard(), getChairmanOverview()])
            .then(([memberResult, chairmanResult]) => {
                if (memberResult.status === 'fulfilled') this.memberAvailable = true;
                if (chairmanResult.status === 'fulfilled') {
                    const overview = chairmanResult.value;
                    this.chairmanAvailable = Boolean(overview.isPlatformAdmin || overview.groupCount > 0);
                }
                if (!this.memberAvailable && !this.chairmanAvailable) {
                    this.error = 'Your portal access is not linked to an Adashe member or administered group. Contact Adashe staff.';
                }
            })
            .finally(() => { this.loading = false; });
    }
}
