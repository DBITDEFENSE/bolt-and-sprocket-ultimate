# UPDATE 36 (T-421): voice script for ElevenLabs

`ELEVENLABS_API_KEY` was not set during the run, so these 112 lines are baked with the local Kokoro voices (the existing fallback). To replace them with the cast's ElevenLabs voices, set the key and run:

```
python gravelight/tools_src/gen_vo.py --only=<the ids below, comma-separated>
```

The ids, speakers and text are in `data/gravelight/vo/lines.json`; the tone per category is in `voice_cast.json` "categories" (grabbed, snatched, falling, deploy and the squad calls are shouted; freed and landed are hurt; first time in the Deep and lights out are quiet). Stage cues in square brackets are not spoken.

## Dutch

| id | line |
|---|---|
| DUT_DEEP_FIRST_01 | [quiet] Salt in the air. Smells like the mines back home. [a breath] I hate that I know that. |
| DUT_DEEP_FREED_01 | [breathing heavily] Okay. Okay. I'm out. I'm out. |
| DUT_DEEP_FREED_02 | [breathing heavily] Don't ever touch me again. You hear me down there? Never. |
| DUT_DEEP_GRABBED_01 | [shouting] Get it off! Get it OFF me! |
| DUT_DEEP_GRABBED_02 | [pained] It's got my arm! Somebody shoot it, I can't turn! |
| DUT_DEPLOY_01 | [shouting] Come on, open! Open! |
| DUT_FALLING_01 | [shouting] Oh God, oh God, where's the cord! |
| DUT_LANDED_01 | [pained] Ground. Ground's good. Ground's my friend. |
| DUT_LANDED_02 | [breathing heavily] Babcia, you would not believe where I just been. |
| DUT_LIGHTS_OUT_01 | [whisper] Lights. No. Come on. |
| DUT_LIGHTS_OUT_02 | [quiet] Okay, it's dark. Everybody keep talking. Keep talking. |
| DUT_SNATCHED_01 | [shouting] No no no, put me down! Put me DOWN! |
| DUT_SNATCHED_02 | [shouting] It's got me! It's got me! Shoot it in the face! |
| DUT_SQ_ABOVE_01 | [shouting] Up! Something big, right above us! |
| DUT_SQ_CALL_DEA_01 | [distant] Deacon! Talk to me, Deacon! |
| DUT_SQ_CALL_JAK_01 | [distant] Jakub! Jakub, answer me! |
| DUT_SQ_CALL_PEG_01 | [distant] Peg! Peg, where are you? Sing out! |
| DUT_SQ_CALL_WRN_01 | [distant] Wren! Wren, where'd you go? |
| DUT_SQ_MATE_GRABBED_01 | [shouting] It's got one of us! Hit it! Hit it! |
| DUT_SQ_SHOOT_CEILING_01 | Ceiling! Shoot the ceiling! |

## Peg

| id | line |
|---|---|
| PEG_DEEP_FIRST_01 | [quiet] Smugglers' workings. Older than the inn, I'd wager. [a pause] Keep your lamps low. |
| PEG_DEEP_FREED_01 | [breathing heavily] Thank you. [a breath] We shan't discuss my language. |
| PEG_DEEP_FREED_02 | [breathing heavily] Right. Right. I am quite all right. |
| PEG_DEEP_GRABBED_01 | [pained] Something has hold of me. [a breath] Shoot it. Now, please. |
| PEG_DEEP_GRABBED_02 | [shouting] Off! Get it off me, damn you! |
| PEG_DEPLOY_01 | [shouting] Pull. Pull, you fool! |
| PEG_FALLING_01 | [shouting] Oh, hell's teeth! |
| PEG_LANDED_01 | [breathing heavily] Down. In one piece. Mostly. |
| PEG_LANDED_02 | [pained] Training said roll. Training was right. |
| PEG_LIGHTS_OUT_01 | [whisper] Lights gone. Nobody move. |
| PEG_LIGHTS_OUT_02 | [quiet] Steady. Your eyes will adjust. Give them a moment. |
| PEG_SNATCHED_01 | [shouting] It has me! Shoot the thing, not me! |
| PEG_SNATCHED_02 | [shouting] Put me down, you filthy brute! |
| PEG_SQ_ABOVE_01 | Above us! Eyes up! |
| PEG_SQ_CALL_DEA_01 | [distant] Deacon! Where are you? |
| PEG_SQ_CALL_DUT_01 | [distant] Dutch! Report! |
| PEG_SQ_CALL_JAK_01 | [distant] Jakub! Where are you? |
| PEG_SQ_CALL_WRN_01 | [distant] Wren! Answer me! |
| PEG_SQ_MATE_GRABBED_01 | It's got one of ours. Fire! |
| PEG_SQ_SHOOT_CEILING_01 | The ceiling! Put rounds into the ceiling! |

## Deacon

| id | line |
|---|---|
| DEA_DEEP_FIRST_01 | [quiet] Feels like a church down here. The wrong kind. |
| DEA_DEEP_FREED_01 | [breathing heavily] Thank you, Jesus. And thank you, whoever pulled that trigger. |
| DEA_DEEP_FREED_02 | [breathing heavily] I'm loose. I'm loose. Don't you ever leave me down here alone. |
| DEA_DEEP_GRABBED_01 | [shouting] Lord! It's got me! Get it off! |
| DEA_DEEP_GRABBED_02 | [pained] Can't move, it's holding me! Somebody! |
| DEA_DEPLOY_01 | [shouting] Open up, now! Open! |
| DEA_FALLING_01 | [shouting] Lord, catch me! |
| DEA_LANDED_01 | [breathing heavily] Still here. Ruthie, I'm still here. |
| DEA_LANDED_02 | [pained] Oh, that's gonna hurt tomorrow. |
| DEA_LIGHTS_OUT_01 | [whisper] Lights went. Lord, keep my feet. |
| DEA_LIGHTS_OUT_02 | [quiet] Dark as a coal sack. Stay close. Stay close now. |
| DEA_SNATCHED_01 | [shouting] No, no, no! I ain't ready to fly! |
| DEA_SNATCHED_02 | [shouting] It's lifting me! Shoot it! Shoot it! |
| DEA_SQ_ABOVE_01 | [shouting] Something up there! Look up! |
| DEA_SQ_CALL_DUT_01 | [distant] Dutch! Holler if you hear me! |
| DEA_SQ_CALL_JAK_01 | [distant] Jakub! Where you at? |
| DEA_SQ_CALL_PEG_01 | [distant] Peg! Peg, where you at? |
| DEA_SQ_CALL_WRN_01 | [distant] Wren! Wren, honey, sing out! |
| DEA_SQ_MATE_GRABBED_01 | [shouting] It's got one of ours! Light it up! |
| DEA_SQ_SHOOT_CEILING_01 | Up top! Shoot that ceiling! |

## Wren

| id | line |
|---|---|
| WRN_DEEP_FIRST_01 | [quiet] Salt on the walls. Like the mine. Like where they took him. |
| WRN_DEEP_FREED_01 | [breathing heavily] Free. Write it down. I was free. |
| WRN_DEEP_FREED_02 | [breathing heavily] Thank you. I owe you a page. |
| WRN_DEEP_GRABBED_01 | [shouting] It holds me! Shoot! Shoot it! |
| WRN_DEEP_GRABBED_02 | [pained] Hands. In the wall. Help me! |
| WRN_DEPLOY_01 | [shouting] Open! Open, please! |
| WRN_FALLING_01 | [shouting] Matko Boska (Mother of God)! |
| WRN_LANDED_01 | [breathing heavily] Ground. I kiss it later. |
| WRN_LANDED_02 | [pained] Still alive. This also goes in the notebook. |
| WRN_LIGHTS_OUT_01 | [whisper] The light. It's gone. |
| WRN_LIGHTS_OUT_02 | [quiet] Don't breathe so loud. It listens. |
| WRN_SNATCHED_01 | [shouting] It takes me up! Shoot it! The face! |
| WRN_SNATCHED_02 | [shouting] No! Let go! Let me go! |
| WRN_SQ_ABOVE_01 | Up! Up, above! |
| WRN_SQ_CALL_DEA_01 | [distant] Deacon! Say something! |
| WRN_SQ_CALL_DUT_01 | [distant] Dutch! Where are you? |
| WRN_SQ_CALL_JAK_01 | [distant] Jakub! Gdzie jesteś? (Where are you?) |
| WRN_SQ_CALL_PEG_01 | [distant] Peg! Peg, answer! |
| WRN_SQ_MATE_GRABBED_01 | It has one of us! Shoot it! |
| WRN_SQ_SHOOT_CEILING_01 | The ceiling! Shoot it! |

## Jakub

| id | line |
|---|---|
| JAK_DEEP_FIRST_01 | [quiet] I know this air. I promised myself never again. [a breath] Come. Stay close. |
| JAK_DEEP_FREED_01 | [breathing heavily] Dziękuję (thank you). I am all right. |
| JAK_DEEP_FREED_02 | [breathing heavily] Out of the dark again. Again. |
| JAK_DEEP_GRABBED_01 | [pained] It has me. Don't hit me. Hit it. |
| JAK_DEEP_GRABBED_02 | [shouting] Here! It holds me here! |
| JAK_DEPLOY_01 | [shouting] Now. Pull now. |
| JAK_FALLING_01 | [shouting] Marta! |
| JAK_LANDED_01 | [breathing heavily] Down. On my feet. |
| JAK_LANDED_02 | [pained] The ground is hard. But it is ground. |
| JAK_LIGHTS_OUT_01 | [whisper] Lights out. Don't run. Listen. |
| JAK_LIGHTS_OUT_02 | [quiet] In the dark, one hand on the wall. It is how we came up. |
| JAK_SNATCHED_01 | [shouting] It takes me! Shoot when it is low! |
| JAK_SNATCHED_02 | [shouting] Shoot it! I will hold on! |
| JAK_SQ_ABOVE_01 | Above! Look up! |
| JAK_SQ_CALL_DEA_01 | [distant] Deacon! Call out! |
| JAK_SQ_CALL_DUT_01 | [distant] Dutch! Answer! |
| JAK_SQ_CALL_PEG_01 | [distant] Peg! Where are you? |
| JAK_SQ_CALL_WRN_01 | [distant] Wren! Gdzie jesteś? (Where are you?) |
| JAK_SQ_MATE_GRABBED_01 | It holds one of us! Shoot it, not them! |
| JAK_SQ_SHOOT_CEILING_01 | The ceiling! Shoot there! |

## Quick chat (the four survivors)

| id | line |
|---|---|
| qc_its_got_one_deacon | It's got one of us! |
| qc_its_got_one_dutch | It's got one of us! |
| qc_its_got_one_peg | It's got one of us! |
| qc_its_got_one_wren | It's got one of us! |
| qc_shoot_ceiling_deacon | Shoot the ceiling! |
| qc_shoot_ceiling_dutch | Shoot the ceiling! |
| qc_shoot_ceiling_peg | Shoot the ceiling! |
| qc_shoot_ceiling_wren | Shoot the ceiling! |
| qc_where_are_you_deacon | Where are you? |
| qc_where_are_you_dutch | Where are you? |
| qc_where_are_you_peg | Where are you? |
| qc_where_are_you_wren | Where are you? |
