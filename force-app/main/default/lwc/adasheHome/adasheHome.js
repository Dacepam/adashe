import { LightningElement } from 'lwc';
import isGuest from '@salesforce/user/isGuest';
import getMemberDashboard from '@salesforce/apex/PortalDashboardController.getMemberDashboard';
import getChairmanOverview from '@salesforce/apex/PortalDashboardController.getChairmanOverview';

const MEMBER_PATHS = { home: '/adashe/', groups: '/adashe/my-groups', contributions: '/adashe/my-contributions', wallet: '/adashe/my-wallet', profile: '/adashe/my-profile' };
const SECTION_BY_PATH = { '/adashe': 'home', '/adashe/my-groups': 'groups', '/adashe/my-contributions': 'contributions', '/adashe/my-wallet': 'wallet', '/adashe/my-profile': 'profile' };

export default class AdasheHome extends LightningElement {
    isGuest = isGuest;
    loading = !isGuest;
    memberAvailable = false;
    chairmanAvailable = false;
    activeExperience = 'member';
    activeSection = 'home';
    chairmanDashboardLabel = 'Chairman dashboard';
    error;
    boundPopState;

    get showRoleSwitcher() { return this.memberAvailable && this.chairmanAvailable; }
    get showPortalNavigation() { return this.memberAvailable || this.chairmanAvailable; }
    get showMemberNavigation() { return this.memberAvailable && (!this.chairmanAvailable || this.activeExperience === 'member'); }
    get showMemberDashboard() { return this.activeSection === 'home' && this.memberAvailable && (!this.chairmanAvailable || this.activeExperience === 'member'); }
    get showChairmanDashboard() { return this.activeSection === 'home' && this.chairmanAvailable && (!this.memberAvailable || this.activeExperience === 'chairman'); }
    get showMemberGroups() { return this.activeSection === 'groups' && this.showMemberNavigation; }
    get showMemberContributions() { return this.activeSection === 'contributions' && this.showMemberNavigation; }
    get showMemberWallet() { return this.activeSection === 'wallet' && this.showMemberNavigation; }
    get showMemberProfile() { return this.activeSection === 'profile' && this.showMemberNavigation; }
    get showGroupDiscovery() { return this.activeSection === 'discover' && this.showMemberNavigation; }
    get showJoinRequestManager() { return this.activeSection === 'requests' && this.chairmanAvailable && (!this.memberAvailable || this.activeExperience === 'chairman'); }
    navClass(section) { return this.activeSection === section ? 'portal-nav-item portal-nav-item_active' : 'portal-nav-item'; }
    get homeNavClass() { return this.navClass('home'); }
    get groupsNavClass() { return this.navClass('groups'); }
    get contributionsNavClass() { return this.navClass('contributions'); }
    get walletNavClass() { return this.navClass('wallet'); }
    get profileNavClass() { return this.navClass('profile'); }
    get discoveryNavClass() { return this.navClass('discover'); }
    get requestsNavClass() { return this.navClass('requests'); }
    get memberSwitchClass() { return this.activeExperience === 'member' ? 'experience-switch experience-switch_active' : 'experience-switch'; }
    get chairmanSwitchClass() { return this.activeExperience === 'chairman' ? 'experience-switch experience-switch_active' : 'experience-switch'; }

    connectedCallback() {
        this.syncSectionFromPath();
        this.boundPopState = () => this.syncSectionFromPath();
        if (typeof window !== 'undefined') window.addEventListener('popstate', this.boundPopState);
        if (this.isGuest) return;
        Promise.allSettled([getMemberDashboard(), getChairmanOverview()])
            .then(([memberResult, chairmanResult]) => {
                if (memberResult.status === 'fulfilled') this.memberAvailable = true;
                if (chairmanResult.status === 'fulfilled') {
                    this.chairmanAvailable = true;
                    this.chairmanDashboardLabel = chairmanResult.value?.isPlatformAdmin ? 'Platform administrator dashboard' : 'Chairman dashboard';
                }
                if (this.chairmanAvailable && this.activeSection === 'home') this.activeExperience = 'chairman';
                else if (this.memberAvailable) this.activeExperience = 'member';
                if (!this.memberAvailable && !this.chairmanAvailable) this.error = 'Your portal access is not linked to an Adashe member or administered group. Contact Adashe staff.';
                else if (this.activeSection !== 'home' && !this.memberAvailable) this.error = 'This destination is available to authenticated members only.';
            }).finally(() => { this.loading = false; });
    }

    disconnectedCallback() {
        if (typeof window !== 'undefined' && this.boundPopState) window.removeEventListener('popstate', this.boundPopState);
    }
    syncSectionFromPath() {
        if (typeof window === 'undefined') return;
        let path = window.location.pathname;
        if (path.length > 1 && path.endsWith('/')) path = path.slice(0, -1);
        this.activeSection = SECTION_BY_PATH[path] || 'home';
    }
    handleExperienceChange(event) {
        const experience = event.currentTarget.dataset.experience;
        if (experience === 'member' || experience === 'chairman') {
            this.activeExperience = experience;
            this.navigateTo('home');
        }
    }
    handleSectionChange(event) {
        const section = event.currentTarget.dataset.section;
        if (Object.prototype.hasOwnProperty.call(MEMBER_PATHS, section) || ['discover', 'requests'].includes(section)) this.navigateTo(section);
    }
    navigateTo(section) {
        this.activeSection = section;
        this.error = undefined;
        const path = MEMBER_PATHS[section];
        if (path && typeof window !== 'undefined' && window.location.pathname !== path) window.history.pushState({}, '', path);
    }
}