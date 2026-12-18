import { CRM } from "@/components/atomic-crm/root/CRM";
import logo from "./rbk-logo.svg";
import "./rbk-theme.css";

// Branding only: every other CRM setting keeps the Atomic CRM defaults.
const App = () => <CRM title="RBK CRM" lightModeLogo={logo} darkModeLogo={logo} />;

export default App;
