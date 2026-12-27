import { LightningElement } from 'lwc';
import isGuest from '@salesforce/user/isGuest';
import getMemberDashboard from '@salesforce/apex/PortalDashboardController.getMemberDashboard';
import getChairmanOverview from '@salesforce/apex/PortalDashboardController.getChairmanOverview';

export default class AdasheHome extends LightningElement {
    isGuest = isGuest;
    loading = !isGuest;
    memberAvailable = false;
    chairmanAvailable = false;
    activeExperience = 'member';
    activeSection = 'dashboard';
    chairmanDashboardLabel = 'Chairman dashboard';
    error;

    get showRoleSwitcher() {
        return this.memberAvailable && this.chairmanAvailable;
    }

    get showPortalNavigation() {
        return this.memberAvailable || this.chairmanAvailable;
    }

    get showMemberDashboard() {
        return this.activeSection === 'dashboard' && this.memberAvailable &&
            (!this.chairmanAvailable || this.activeExperience === 'member');
    }

    get showChairmanDashboard() {
        return this.activeSection === 'dashboard' && this.chairmanAvailable &&
            (!this.memberAvailable || this.activeExperience === 'chairman');
    }

    get showDiscoveryNavigation() {
        return this.memberAvailable &&
            (!this.chairmanAvailable || this.activeExperience === 'member');
    }

    get showRequestsNavigation() {
        return this.chairmanAvailable &&
            (!this.memberAvailable || this.activeExperience === 'chairman');
    }

    get showGroupDiscovery() {
        return this.activeSection === 'discover' && this.showDiscoveryNavigation;
    }

    get showJoinRequestManager() {
        return this.activeSection === 'requests' && this.showRequestsNavigation;
    }

    get dashboardNavClass() {
        return this.activeSection === 'dashboard' ? 'portal-nav-item portal-nav-item_active' : 'portal-nav-item';
    }

    get discoveryNavClass() {
        return this.activeSection === 'discover' ? 'portal-nav-item portal-nav-item_active' : 'portal-nav-item';
    }

    get requestsNavClass() {
        return this.activeSection === 'requests' ? 'portal-nav-item portal-nav-item_active' : 'portal-nav-item';
    }

    get memberSwitchClass() {
        return this.activeExperience === 'member'
            ? 'experience-switch experience-switch_active' : 'experience-switch';
    }

    get chairmanSwitchClass() {
        return this.activeExperience === 'chairman'
            ? 'experience-switch experience-switch_active' : 'experience-switch';
    }

    handleExperienceChange(event) {
        const experience = event.currentTarget.dataset.experience;
        if (experience === 'member' || experience === 'chairman') {
            this.activeExperience = experience;
            this.activeSection = 'dashboard';
        }
    }

    handleSectionChange(event) {
        const section = event.currentTarget.dataset.section;
        if (['dashboard', 'discover', 'requests'].includes(section)) {
            this.activeSection = section;
        }
    }

    connectedCallback() {
        if (this.isGuest) return;
        Promise.allSettled([getMemberDashboard(), getChairmanOverview()])
            .then(([memberResult, chairmanResult]) => {
                if (memberResult.status === 'fulfilled') this.memberAvailable = true;
                if (chairmanResult.status === 'fulfilled') {
                    this.chairmanAvailable = true;
                    this.chairmanDashboardLabel =
                        chairmanResult.value?.isPlatformAdmin
                            ? 'Platform administrator dashboard'
                            : 'Chairman dashboard';
                }
                if (this.chairmanAvailable) {
                    this.activeExperience = 'chairman';
                } else if (this.memberAvailable) {
                    this.activeExperience = 'member';
                }
                if (!this.memberAvailable && !this.chairmanAvailable) {
                    this.error = 'Your portal access is not linked to an Adashe member or administered group. Contact Adashe staff.';
                }
            })
            .finally(() => { this.loading = false; });
    }
}
