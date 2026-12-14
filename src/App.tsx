import { Link, Route, Routes } from "react-router-dom";
import { ArrowRight, BookOpen, GraduationCap, LockKeyhole, Sparkles } from "lucide-react";

function Home() {
  return (
    <main>
      <section className="hero">
        <div className="eyebrow"><span className="pulse" /> THE NEXT ERA OF LEARNING</div>
        <h1>Build skills.<br /><span>Shape the future.</span></h1>
        <p className="hero-copy">Practical learning for curious minds, ambitious builders, and tomorrow’s technology leaders.</p>
        <div className="hero-actions">
          <a className="primary-btn" href="#courses">Explore courses <ArrowRight size={17} /></a>
          <Link className="text-btn" to="/signin">Student sign in</Link>
        </div>
        <div className="hero-foot"><span>CYAZOR AI ACADEMY</span><span>LEARN · CREATE · ADVANCE</span></div>
      </section>
      <section className="intro">
        <div><span className="section-kicker">A PLACE TO GROW</span><h2>Learning that moves<br />you forward.</h2></div>
        <p>Discover structured courses and guided learning experiences. Your learning space keeps your courses, materials, and progress together.</p>
      </section>
      <section className="courses" id="courses">
        <div className="section-heading"><div><span className="section-kicker">THE ACADEMY</span><h2>Explore the catalogue</h2></div><span className="catalogue-tag">COURSES</span></div>
        <div className="empty-catalogue"><div className="empty-icon"><BookOpen size={24} /></div><h3>New courses are on the way.</h3><p>The academy team is preparing its course catalogue. Please check back soon.</p></div>
      </section>
      <section className="feature-strip">
        <div><GraduationCap /><h3>Structured learning</h3><p>Courses organised around clear learning goals.</p></div>
        <div><Sparkles /><h3>One learning space</h3><p>Keep lessons, resources, and progress together.</p></div>
        <div><LockKeyhole /><h3>Private student area</h3><p>Your enrolled learning content stays protected.</p></div>
      </section>
    </main>
  );
}

function SignIn() {
  return <main className="simple-page"><span className="section-kicker">YOUR LEARNING SPACE</span><h1>Student sign in</h1><p>Student authentication will be available after the academy connects its Supabase project.</p><Link className="primary-btn" to="/">Back to home <ArrowRight size={17} /></Link></main>;
}

function Confirmation() {
  return <main className="simple-page"><span className="section-kicker">ENROLMENT</span><h1>Payment confirmation</h1><p>Your course access is confirmed only after the academy’s secure payment verification process validates the transaction. A redirect alone does not grant access.</p><Link className="primary-btn" to="/">Return to academy <ArrowRight size={17} /></Link></main>;
}

export default function App() {
  return <div className="site-shell">
    <header className="topbar">
      <Link to="/" className="brand"><span className="brand-mark">C</span><span>CYAZOR <b>AI ACADEMY</b></span></Link>
      <nav><a href="/#courses">Courses</a><Link to="/signin">Student portal</Link><Link className="nav-cta" to="/signin">Get started <ArrowRight size={15} /></Link></nav>
    </header>
    <Routes><Route path="/" element={<Home />} /><Route path="/signin" element={<SignIn />} /><Route path="/confirmation" element={<Confirmation />} /><Route path="*" element={<Home />} /></Routes>
    <footer><Link to="/" className="brand footer-brand"><span className="brand-mark">C</span><span>CYAZOR <b>AI ACADEMY</b></span></Link><span>© {new Date().getFullYear()} CyAzor AI Academy</span><span>Learn with purpose.</span></footer>
  </div>;
}