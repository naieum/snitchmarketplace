# Stack hardening: Java / Spring

Load on Spring dependencies or Java/Kotlin controllers. Read the installed Spring Security version, filter-chain matchers and selected chain before treating defaults as effective.

| Search candidates | Category | Verify |
|---|---|---|
| `JdbcTemplate`, `createNativeQuery`, SQL concatenation | 01 | bound values versus query text |
| `@PreAuthorize`, `SecurityFilterChain`, `permitAll` | 28 | actual endpoint/object authorization |
| `.csrf`, `ignoringRequestMatchers`, `AbstractHttpConfigurer::disable` | 47 | browser cookie authority and effective protection |
| `WebClient`, `RestTemplate`, user-selected URI | 05 | destination and redirect controls |
| template unescaped output / HTML responses | 02 | source and output escaping |

Spring Security enables CSRF protection for unsafe methods by default. A missing explicit `.csrf(...)` is not a Finding when the effective chain keeps that default. A disabling/exclusion setting is a candidate: prove a cookie-authenticated mutation reachable without another effective protection. Header-only bearer auth does not by itself create CSRF.

Docs checked 2026-10-06: [Spring Security CSRF](https://docs.spring.io/spring-security/reference/servlet/exploits/csrf.html), current page version 7.1.1. This is guidance, not evidence of the scanned project's version or filter chain. Quote its config/installed framework code for Passes; never declare auth absent solely because an annotation is missing.
