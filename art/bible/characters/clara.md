# Clara Vane (`clara`) - character bible

26, compositor and anonymous crime writer. Height 1.68 m, 7.5 heads, slim-athletic, shoulders slightly narrow, long legs read through a shortened hem. Hero budget: <=60k tris, <=80 bones, 2x2048 + hair 1024.
Palette hooks: coat `#1F5C5A` (deep teal), dress `#4A4D52` (dark grey), brass/ink accents. Never use oxblood on her.

## 1. Six silhouette/costume concepts

| # | Concept | One-line pitch | Silhouette at 30 m in fog | 1854 accuracy and mobility | Gameplay fit |
|---|---|---|---|---|---|
| A | **Redingote with pelerine** | Fitted knee-length teal wool coat, short shoulder cape, split skirt tails, over a shortened grey day dress | Narrow waist, flared coat tails, cape makes a "T" shoulder line; teal blob with a pale face and no hat | Redingotes and pelerines are 1850s walking dress. Mobility: tails split to the hip with a hidden button-tab, dress hem 12 cm above ground, one corded petticoat (no cage; cage crinoline is c.1856), elbow-length sleeves with slit cuffs | Tails and cape give 4 readable cloth chains; the cape lifts on dodge so counters read |
| B | **Inverness-style cape coat** | Teal sleeveless cape-coat, arms through slits | Bell/triangle, almost no arms visible | Period-plausible, but arms hidden, so jab/cross and ink-stained hands read badly | Poor: combat silhouette lost |
| C | **Printer's apron and shirtsleeves** | Dark apron over rolled sleeves, teal only as a scarf | Rectangular apron, small teal flag | Accurate for a compositor, but the teal coat is a spec requirement and the look is "shop girl" not "detective" | Strong hands, weak hero read; keep as an unlock/print-shop variant idea only |
| D | **Zouave jacket and bell skirt** | Short teal braided jacket over full dark skirt | Wide bell skirt, short torso | Zouave jackets were fashionable (Crimea/Algeria echo). Bell skirt restricts vault/climb, needs a bigger crinoline | Skirt clipping on every traversal; rejected for cost |
| E | **Trousered "bloomer" reformer** | Teal paletot, knee tunic over trousers | Near-masculine column, very mobile | Bloomers existed (1851) but marked her as a radical and would draw the whole street; breaks the "period-aware, hides in plain sight" tone | Easy rig, wrong story |
| F | **Hooded teal cloak** | Ankle-length hooded cloak, grey dress beneath | Tall shroud, hood hides the face | Plausible, but the face is hidden and it hampers fighting | Fails pillar 3 (watch her face) |

### Chosen: A, "Redingote with pelerine"
Why: only A keeps the face and both arms visible, reads as a distinct "fitted torso + flared tails" shape against the A-triangle of Okafor, the column of Hale/Slade and the small slouch of Finn, gives four clean cloth chains inside the bone budget, and each period constraint (shortened hem, one petticoat, split tails) has an honest 1854 reason (a working woman who walks the length of Soho). Failure mode to watch: the pelerine hiding the shoulders in combat. It must stop at the upper arm, with a front opening for the hands.

## 2. Personality traits and how they show

| Trait | Posture | Animation expression |
|---|---|---|
| Stubborn | Weight slightly forward, chin level, feet hip-width | Idle: slow settle, one foot planted; walk keeps a straight line, never veers for others |
| Curious | Head tilts 8-12 deg, eyes lead the head by 4 frames | Look-around idle: eyes, head, then shoulders; examine kneel with a close lean |
| Wry/witty | One brow cocked, mouth corner pulls | Dialog micro-tell: half-smile before a quip; sceptical lean with hip cock |
| Guarded | Arms fold, satchel strap gripped in left hand | Idle variant 2: hand on strap; flinch-and-recover on loud noise |
| Resourceful/scrappy | Low centre of mass, ready knees | Guard stance wide and a little hunched, hands open not fisted; improvises with whatever is near |

## 3. Face
- Shape: oval, soft but defined jaw, cheekbones moderately high, small chin cleft optional. Idealised per spec: eyes ~8% larger, clean skin with faint freckles on the nose.
- Brows: dark chestnut `#4B2E1F`, thick, expressive, a slight natural arch; the right brow lifts more easily (her tell). Brows must be separate geometry or a mask that blend shapes can move.
- Eyes: hazel-green `#6B7F4A` with amber ring, large catchlight, upper lid heavy, long lashes (not heavy cosmetics, period-plausible). Left eye marginally squints when sceptical.
- Hair: chestnut `#7A4A2A`, warm highlights `#A8683A`; pinned up in a low twisted chignon with two tortoiseshell pins; 4 loose strands (2 at the temples, 1 at the nape, 1 at the right ear that falls forward when she leans). Strands are thin hair cards, each with 2 bones. Hair shader: anisotropic band.
- Skin: fair London pallor with warm cheeks `#E7B79A`; faint ink smudge on the right cheekbone (decal, off in the formal variant).

## 4. Costume layers (inside out)
1. Chemise and drawers (hidden, skinned for clipping safety) - cotton `#E8E0D0`.
2. Corset (short, working stays, hinted at the waist) - drab cotton `#B7A98C`.
3. One corded petticoat - off-white `#D9D2C2`, gives the skirt its shape; visible only at dodge and the vault.
4. Day dress: bodice and skirt in dark-grey wool/cotton `#4A4D52` with a thin black braid at the hem; hem 12 cm above ground; mud-tide on the lower 15 cm. High neck with a small white linen collar `#E8E4D8` (ink-greyed at the edge).
5. Redingote: deep teal wool `#1F5C5A`, fine twill weave, knee length, fitted waist, six horn buttons `#2B2A28` (one missing at the bottom, a deliberate tell), collar to the throat when raised, notched revers, slit cuffs. Lining: dark mustard `#8C6A1E`, visible when the tails fly.
6. Pelerine: same teal, shoulder-length, with a scalloped edge, black silk braid `#161616`; lighter teal wear on the edge `#2A6E69`.
7. Boots: lace-up ankle boots, black leather `#1C1A18`, low 3 cm heel, scuffed toes; dark grey stockings.
8. Gloves: wool fingerless mitts `#3A3733` at day (so ink hands show); formal variant swaps for kid gloves.

Materials: wool = high roughness (0.85) with fuzz rim at 0.15; leather 0.5; braid sheen 0.4; horn buttons 0.35.
Wear: shoulder seams faded teal `#2A6E69`, elbow pilling, hem mud and a darned patch on the left tail, lining peeking from a torn hem on the right tail. Ink: black-blue `#1B2238` on the right index/middle fingertips and thumb, a smear on the left cuff, a speck line on the collar.

## 5. Carried props
- Satchel: worn leather `#6B4A2E`, cross-body on the right hip, brass buckle; flap with an embossed press stamp. Contains notebook (cloth-bound, pencil on a cord), folded casebook pages, a small tin of ink pellets.
- Hatpin: 12 cm steel with a jet bead, lives in the left collar/pinned in the chignon; drawn for the lockpick clip, and as a weapon prop for the "dirty trick" jab.
- Optional: a printer's composing stick in a pocket (swing prop, small).

## 6. Variants (same rig, same body, swapped meshes/materials)
| Variant | Changes | Use |
|---|---|---|
| `clara_rain` | Wet-dark wool (albedo -25%, roughness -0.3), collar up, hair slicked, a plain black bonnet (straw removed) tied under the chin, a dark cotton rain cloak optional; drip emitters on the pelerine and hem | River chapters, `wetness`>0.6 |
| `clara_injured` | Mud to the knee and left side, torn left tail, split lip and small cut on the brow, bonnet gone, hair half-fallen, left hand holds the ribs | After the wharf brawl and chase; swap on a story flag |
| `clara_formal` | Coat replaced by a teal-and-grey silk walking dress with the same cut, kid gloves, a small teal bonnet with a grey ribbon, hair neat, no ink on the face, no satchel (reticule) | Invitations, inquest, Hale scene |

## 7. Twelve named expressions (blend shapes; ids are `expr_*`)
`neutral`, `smile_wry` (one corner, right brow up), `smile_warm`, `curious` (brows up 20%, head tilt), `sceptical` (left eye squint, right brow cock), `shocked` (brows high, eyes wide, mouth open), `determined` (brows down-in, jaw set), `angry` (brows hard down, nostrils flare), `worried` (inner brows up, lip press), `pained` (eyes shut tight, teeth bared), `amused_laugh` (eyes crinkle, mouth open wide), `triumphant` (chin lift, big grin, brows high). Shapes must be combinable with the 15 visemes and the blink (additive). Pass test: every pair of expressions is distinguishable by silhouette-of-brows-and-mouth at 256 px head crop.

## 8. Eight dialog gestures (upper-body layer)
| Gesture | Tone |
|---|---|
| `g_explain` (open palm, small circles) | neutral/informational |
| `g_press` (forefinger jab at chest height, lean in) | pressing a statement |
| `g_present` (hand extends holding clue item, eyes on target) | present evidence |
| `g_scoff_cross` (arms crossed, hip cock) | sceptical, challenging |
| `g_think` (fingers to lip/notebook tap) | musing, deduction |
| `g_concede` (palms up, shoulders drop) | disarming/apologetic |
| `g_confide` (lean, hand half-covering the mouth) | quiet, secret |
| `g_dismiss` (flat sweep of the right hand) | impatient, cutting off |
Rules: gestures keep the satchel hand mostly still; every gesture returns to idle within 12 frames.

## 9. Locomotion and fighting personality
- Walk: purposeful, a short stride because of the skirt; sprint drops the arms and leans in, tails stream; crouch-walk with one hand holding the skirt out of the mud.
- Vault/climb: grabs the hem with the left hand, plants a boot and goes over sideways; ledge shimmy is hand-tight and silent.
- Fighting: not a brawler. Guard low and wide, hands open, weight on the back foot. Jab and cross are quick and slightly sloppy (hit-and-step-back), the shove is shoulder-led.
- Counter (the core skill): catch the wrist, rotate to the hip, throw; she then rubs the hand and glances at the victim (a wry beat).
- Dirty tricks: hatpin to the hand/boot toe, ink pellet throw to the face, kick to the shin, grab a sleeve and shove into barrels; improvised swings: bottle, chair, oar, composing stick; finishers into the river or over railings with a "sorry" shrug.
- Hit-react: she gasps and stumbles but never goes limp; knockdown get-up has a determined glare.

## 10. Cloth notes (bones)
| Panel | Bone chain | Notes |
|---|---|---|
| Coat tail front L/R (2 chains) | 3 bones each | `SpringBoneSimulator3D`; limit 60 deg swing; stiff root |
| Coat tail back L/R (2 chains) | 3 bones each | Split at the centre vent; longer, lighter damping |
| Pelerine | 2 chains x 2 bones (left, right) | Short; pinned at the collar; collision capsules on the arms |
| Skirt (below the coat) | 4 bones in a hem ring, driven by thigh bones | Not springy; corrective limits at 90 deg hip flexion (climb, vault) |
| Hair loose strands | 4 strands x 2 bones | Hair only, tiny stiffness |
| Satchel strap/flap | 1 bone | Light bounce |
| Pins/hatpin | none (rigid) | |
Total: about 20 cloth bones out of the 80 budget. Test poses: sprint, dodge, vault low, climb-up 1.5 m, kneel-examine, crouch-walk, knockdown. No tail may pass through the legs or the satchel.

## 11. Testable silhouette checks
- At 30 m in fog: teal coat reads as a vertical flare with a "T" shoulder line; no hat; dark skirt hem stripe.
- Side view: pelerine ends above the elbow, tails break the back line below the hips.
- Hands visible in guard stance: ink fingers distinguishable at 4 m.
